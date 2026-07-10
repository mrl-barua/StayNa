import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  Logger,
  UnauthorizedException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import { Prisma, Role, User } from '@prisma/client';
import * as bcrypt from 'bcrypt';
import { createHash, randomBytes, randomInt } from 'crypto';
import { EmailDriver } from '../notifications/delivery/email.driver';
import { NotificationType } from '../notifications/notification-types';
import { NotificationsService } from '../notifications/notifications.service';
import { PrismaService } from '../prisma/prisma.service';
import { UploadsService } from '../uploads/uploads.service';
import { appendAudit } from '../common/audit';
import {
  ChangeEmailDto,
  ChangePasswordDto,
  DeleteAccountDto,
  ForgotPasswordDto,
  LoginDto,
  RegisterDto,
  ResendVerificationDto,
  ResetPasswordDto,
  VerifyEmailDto,
} from './dto/auth.dto';

export interface TokenPair {
  accessToken: string;
  refreshToken: string;
}

/**
 * How long a rotated refresh token keeps working. Concurrent refreshes with the
 * same token (e.g. the admin BFF firing parallel requests) all land inside this
 * window and each get a fresh pair; reuse beyond it is treated as theft/staleness.
 */
export const REFRESH_REUSE_GRACE_MS = 10_000;

const RESET_CODE_TTL_MS = 15 * 60 * 1000;
const RESET_CODE_MAX_ATTEMPTS = 5;

// Email-verification codes mirror the reset-code design exactly.
const VERIFY_CODE_TTL_MS = 15 * 60 * 1000;
const VERIFY_CODE_MAX_ATTEMPTS = 5;

/**
 * Tombstone email for a deleted account. Keyed by the (immutable) user id so
 * it stays unique, on a reserved-by-RFC2606 domain so it can never route —
 * and, crucially, the original address is freed for re-registration.
 */
export const deletedEmailTombstone = (userId: string) =>
  `deleted-${userId}@deleted.invalid`;

/**
 * A real cost-10 bcrypt hash (of a random throwaway string) compared against
 * when a login email doesn't exist, so unknown-email and wrong-password
 * rejections take the same time — otherwise response latency is an
 * account-enumeration oracle.
 */
const DUMMY_PASSWORD_HASH =
  '$2b$10$Rb2C0Wk58CznPkAIGNgCGec0O9nSrOG5aRDJ8uHoPU9E/1uisXb1e';

@Injectable()
export class AuthService {
  private readonly logger = new Logger(AuthService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly jwtService: JwtService,
    private readonly config: ConfigService,
    private readonly notifications: NotificationsService,
    private readonly email: EmailDriver,
    private readonly uploads: UploadsService,
  ) {}

  async register(dto: RegisterDto) {
    const invite = await this.prisma.inviteCode.findUnique({
      where: { code: dto.inviteCode.trim().toUpperCase() },
      include: {
        tenancy: {
          include: {
            room: {
              select: { name: true, house: { select: { ownerId: true } } },
            },
          },
        },
      },
    });
    if (!invite || invite.usedAt || invite.expiresAt < new Date()) {
      throw new BadRequestException('Invite code is invalid or expired');
    }
    if (invite.tenancy.status !== 'INVITED') {
      throw new BadRequestException('This invitation is no longer open');
    }

    const existing = await this.prisma.user.findUnique({
      where: { email: dto.email.toLowerCase() },
    });
    if (existing) throw new ConflictException('Email is already registered');

    const passwordHash = await bcrypt.hash(dto.password, 10);
    const user = await this.prisma.$transaction(async (tx) => {
      // Consume the invite conditionally INSIDE the transaction: the usedAt
      // pre-check above is a fast path only, and two concurrent registrations
      // could both pass it. updateMany's `usedAt: null` filter makes the DB
      // the arbiter — the loser matches zero rows and rolls back, instead of
      // silently stealing tenancy.userId from the winner.
      const consumed = await tx.inviteCode.updateMany({
        where: { id: invite.id, usedAt: null },
        data: { usedAt: new Date() },
      });
      if (consumed.count === 0) {
        throw new ConflictException('This invite code has already been used');
      }
      let created: User;
      try {
        created = await tx.user.create({
          data: {
            role: Role.TENANT,
            email: dto.email.toLowerCase(),
            passwordHash,
            name: dto.name,
            phone: dto.phone,
          },
        });
      } catch (err) {
        // The email-exists pre-check races the same way; map the unique
        // violation to the same 409 the pre-check gives instead of a 500.
        if (
          err instanceof Prisma.PrismaClientKnownRequestError &&
          err.code === 'P2002'
        ) {
          throw new ConflictException('Email is already registered');
        }
        throw err;
      }
      await tx.tenancy.update({
        where: { id: invite.tenancyId },
        data: { userId: created.id, status: 'ACTIVE' },
      });
      return created;
    });

    // Soft verification: email a 6-digit code so the tenant can prove the
    // address (and catch a typo). NEVER blocks registration — SMTP may be
    // absent and a failed code write must not undo a successful signup.
    try {
      await this.issueEmailVerification(user.id, user.email);
    } catch (e) {
      this.logger.error(
        `Failed to issue email verification at registration: ${(e as Error).message}`,
      );
    }

    // Tell the owner their invite was accepted and the tenancy is now active.
    await this.notifications.create({
      userId: invite.tenancy.room.house.ownerId,
      type: NotificationType.TENANCY_JOINED,
      title: 'Tenant joined',
      body: `${dto.name} accepted your invite for room ${invite.tenancy.room.name}.`,
      payload: { tenancyId: invite.tenancyId },
    });

    return this.buildAuthResponse(user);
  }

  async login(dto: LoginDto) {
    const user = await this.prisma.user.findUnique({
      where: { email: dto.email.toLowerCase() },
    });
    // Always burn a bcrypt compare — against a static dummy hash when the
    // email is unknown — so timing doesn't reveal whether the account exists.
    const passwordMatches = await bcrypt.compare(
      dto.password,
      user?.passwordHash ?? DUMMY_PASSWORD_HASH,
    );
    if (!user || !passwordMatches) {
      throw new UnauthorizedException('Incorrect email or password');
    }
    if (!user.active) {
      throw new UnauthorizedException('This account has been suspended');
    }
    return this.buildAuthResponse(user);
  }

  async refresh(rawToken: string) {
    const tokenHash = this.hashToken(rawToken);
    const stored = await this.prisma.refreshToken.findUnique({
      where: { tokenHash },
      include: { user: true },
    });
    if (!stored || stored.expiresAt < new Date()) {
      throw new UnauthorizedException('Refresh token is invalid or expired');
    }
    if (!stored.user.active) {
      // suspended after issuing — kill the session
      await this.prisma.refreshToken.delete({ where: { id: stored.id } });
      throw new UnauthorizedException('This account has been suspended');
    }

    const now = new Date();
    if (stored.rotatedAt) {
      if (now.getTime() - stored.rotatedAt.getTime() > REFRESH_REUSE_GRACE_MS) {
        // Reuse past the grace window — stale or stolen; burn it.
        await this.prisma.refreshToken.delete({ where: { id: stored.id } });
        throw new UnauthorizedException('Refresh token is invalid or expired');
      }
      // Grace reuse: a concurrent refresh already rotated this token. Issue
      // another fresh pair and leave the row untouched so the window has a
      // single fixed anchor.
      return this.buildAuthResponse(stored.user);
    }

    // First use: mark the row rotated (kept for the grace window, cleaned up by
    // logout/suspend/password-change or on later refreshes) and issue a new pair.
    return this.prisma.$transaction(async (tx) => {
      await tx.refreshToken.update({
        where: { id: stored.id },
        data: { rotatedAt: now },
      });
      // Housekeeping: rows whose grace window has lapsed can never be used
      // again — drop them so rotation doesn't accrete a row per refresh.
      await tx.refreshToken.deleteMany({
        where: {
          userId: stored.userId,
          rotatedAt: { lt: new Date(now.getTime() - REFRESH_REUSE_GRACE_MS) },
        },
      });
      return this.buildAuthResponse(stored.user, tx);
    });
  }

  /**
   * Revoke sessions. With a refresh token: only that session dies (per-device
   * logout — looked up by its SHA-256 hash, scoped to the caller so nobody can
   * kill another user's session). Without one: every session dies (the
   * original logout-everywhere behavior, kept for older clients).
   */
  async logout(userId: string, refreshToken?: string) {
    await this.prisma.refreshToken.deleteMany({
      where: {
        userId,
        ...(refreshToken ? { tokenHash: this.hashToken(refreshToken) } : {}),
      },
    });
  }

  /**
   * Change the password of a signed-in user. Revokes every refresh token (all
   * other devices die), then returns a fresh login-shaped response so the
   * current device stays signed in.
   */
  async changePassword(userId: string, dto: ChangePasswordDto) {
    const user = await this.prisma.user.findUniqueOrThrow({
      where: { id: userId },
    });
    if (!(await bcrypt.compare(dto.currentPassword, user.passwordHash))) {
      throw new BadRequestException('Current password is incorrect');
    }
    const passwordHash = await bcrypt.hash(dto.newPassword, 10);
    // The user picked this password themselves, so an admin-issued temp
    // password (mustChangePassword) is considered rotated here.
    const updated = await this.prisma.user.update({
      where: { id: userId },
      data: { passwordHash, mustChangePassword: false },
    });
    await this.prisma.refreshToken.deleteMany({ where: { userId } });
    return this.buildAuthResponse(updated);
  }

  /**
   * Start the forgot-password flow. Always resolves to `{}` so the response
   * never reveals whether an account exists. For a real, active account:
   * outstanding unused codes are invalidated, a 6-digit code is stored (SHA-256
   * hash only, 15-minute expiry) and emailed via the shared SMTP driver.
   */
  async forgotPassword(dto: ForgotPasswordDto) {
    const user = await this.prisma.user.findUnique({
      where: { email: dto.email.toLowerCase() },
    });
    if (!user || !user.active) return {};

    const code = randomInt(0, 1_000_000).toString().padStart(6, '0');
    await this.prisma.$transaction([
      // A new request supersedes any outstanding code.
      this.prisma.passwordResetCode.deleteMany({
        where: { userId: user.id, usedAt: null },
      }),
      this.prisma.passwordResetCode.create({
        data: {
          userId: user.id,
          codeHash: this.hashToken(code),
          expiresAt: new Date(Date.now() + RESET_CODE_TTL_MS),
        },
      }),
    ]);

    if (this.email.enabled) {
      try {
        await this.email.send(user.email, {
          subject: 'Your StayNa password reset code',
          text:
            `Your password reset code is ${code}. It expires in 15 minutes.\n\n` +
            `If you didn't request this, you can ignore this email.`,
        });
      } catch (e) {
        // Same 200 either way — a delivery hiccup must not become an oracle.
        this.logger.error(
          `Failed to send password reset email: ${(e as Error).message}`,
        );
      }
    } else if (process.env.NODE_ENV !== 'production') {
      // Dev convenience only: SMTP is env-gated and often off locally.
      this.logger.warn(
        `SMTP disabled — password reset code for ${user.email}: ${code}`,
      );
    }
    return {};
  }

  /**
   * Finish the forgot-password flow. Every failure path throws the same
   * generic 400 (no account/code oracle). Codes are single-use, expire after
   * 15 minutes and die after 5 wrong attempts. Success revokes every session;
   * the user then logs in normally.
   */
  async resetPassword(dto: ResetPasswordDto) {
    const invalid = () => new BadRequestException('Invalid or expired code');

    const user = await this.prisma.user.findUnique({
      where: { email: dto.email.toLowerCase() },
    });
    if (!user || !user.active) throw invalid();

    const reset = await this.prisma.passwordResetCode.findFirst({
      where: { userId: user.id, usedAt: null },
      orderBy: { createdAt: 'desc' },
    });
    if (
      !reset ||
      reset.expiresAt < new Date() ||
      reset.attempts >= RESET_CODE_MAX_ATTEMPTS
    ) {
      throw invalid();
    }
    if (this.hashToken(dto.code) !== reset.codeHash) {
      // Count the miss; from the 5th wrong attempt the guard above rejects the
      // code outright, so it can never be brute-forced past 5 tries.
      await this.prisma.passwordResetCode.update({
        where: { id: reset.id },
        data: { attempts: { increment: 1 } },
      });
      throw invalid();
    }

    const passwordHash = await bcrypt.hash(dto.newPassword, 10);
    await this.prisma.$transaction([
      // Burn the code first — single-use even if a concurrent reset races us.
      this.prisma.passwordResetCode.update({
        where: { id: reset.id },
        data: { usedAt: new Date() },
      }),
      this.prisma.user.update({
        where: { id: user.id },
        // Self-chosen password — an admin-issued temp password counts rotated.
        data: { passwordHash, mustChangePassword: false },
      }),
      // Every session dies; the user signs in again with the new password.
      this.prisma.refreshToken.deleteMany({ where: { userId: user.id } }),
    ]);
    return {};
  }

  /**
   * Finish email verification. Mirrors resetPassword: every failure path
   * throws the same generic 400 (no account/code oracle), codes are
   * single-use, expire after 15 minutes and die after 5 wrong attempts.
   */
  async verifyEmail(dto: VerifyEmailDto) {
    const invalid = () => new BadRequestException('Invalid or expired code');

    const user = await this.prisma.user.findUnique({
      where: { email: dto.email.toLowerCase() },
    });
    if (!user || !user.active) throw invalid();

    const row = await this.prisma.emailVerificationCode.findFirst({
      where: { userId: user.id, usedAt: null },
      orderBy: { createdAt: 'desc' },
    });
    if (
      !row ||
      row.expiresAt < new Date() ||
      row.attempts >= VERIFY_CODE_MAX_ATTEMPTS
    ) {
      throw invalid();
    }
    if (this.hashToken(dto.code) !== row.codeHash) {
      await this.prisma.emailVerificationCode.update({
        where: { id: row.id },
        data: { attempts: { increment: 1 } },
      });
      throw invalid();
    }

    await this.prisma.$transaction([
      // Burn the code first — single-use even if a concurrent verify races us.
      this.prisma.emailVerificationCode.update({
        where: { id: row.id },
        data: { usedAt: new Date() },
      }),
      this.prisma.user.update({
        where: { id: user.id },
        data: { emailVerifiedAt: new Date() },
      }),
    ]);
    return {};
  }

  /**
   * Re-send the verification code. Always resolves `{}` (no existence
   * oracle); silently does nothing for unknown, suspended, or
   * already-verified accounts. Email-keyed throttling (AppThrottlerGuard)
   * caps how often one address can be targeted.
   */
  async resendVerification(dto: ResendVerificationDto) {
    const user = await this.prisma.user.findUnique({
      where: { email: dto.email.toLowerCase() },
    });
    if (!user || !user.active || user.emailVerifiedAt) return {};
    await this.issueEmailVerification(user.id, user.email);
    return {};
  }

  /**
   * Correct a typo'd registration email. Only allowed while the current email
   * is UNVERIFIED (once verified, the address is trusted and identity-bearing
   * — changing it becomes a support operation), and only with the account
   * password (a hijacked session must not be able to re-point the mailbox).
   * Re-sends a verification code to the corrected address.
   */
  async changeEmail(userId: string, dto: ChangeEmailDto) {
    const user = await this.prisma.user.findUniqueOrThrow({
      where: { id: userId },
    });
    if (user.emailVerifiedAt) {
      throw new ConflictException(
        'This email is already verified and can no longer be changed here',
      );
    }
    if (!(await bcrypt.compare(dto.password, user.passwordHash))) {
      throw new BadRequestException('Password is incorrect');
    }

    const newEmail = dto.newEmail.toLowerCase();
    let updated: User;
    try {
      updated = await this.prisma.user.update({
        where: { id: userId },
        data: { email: newEmail },
      });
    } catch (err) {
      if (
        err instanceof Prisma.PrismaClientKnownRequestError &&
        err.code === 'P2002'
      ) {
        throw new ConflictException('Email is already registered');
      }
      throw err;
    }

    // Old-address codes die inside issueEmailVerification's supersede step;
    // a fresh code goes to the corrected address. Best-effort, like register.
    try {
      await this.issueEmailVerification(userId, newEmail);
    } catch (e) {
      this.logger.error(
        `Failed to re-issue email verification after change-email: ${(e as Error).message}`,
      );
    }

    return {
      id: updated.id,
      role: updated.role,
      email: updated.email,
      name: updated.name,
      phone: updated.phone,
      mustChangePassword: updated.mustChangePassword,
      emailVerified: updated.emailVerifiedAt !== null,
    };
  }

  /**
   * Self-service account deletion (Google Play requirement), matching the
   * published privacy policy: PII is deleted/anonymized, but bills and
   * payments — the financial ledger — are preserved for reconciliation.
   *
   * Soft delete: the row stays with `active=false` (JwtAuthGuard's active
   * check kills live access tokens immediately), every refresh session and
   * device token is revoked, PII on the User row is anonymized and the email
   * replaced by a unique tombstone so the real address can re-register later.
   * Owners with non-archived tenancies and tenants with an ACTIVE tenancy are
   * blocked with a 409 until they wind those down.
   */
  async deleteAccount(userId: string, dto: DeleteAccountDto) {
    const user = await this.prisma.user.findUniqueOrThrow({
      where: { id: userId },
    });
    if (user.role === Role.ADMIN) {
      throw new ForbiddenException(
        'Platform admin accounts cannot be deleted here',
      );
    }
    if (!(await bcrypt.compare(dto.password, user.passwordHash))) {
      throw new BadRequestException('Password is incorrect');
    }

    if (user.role === Role.TENANT) {
      const active = await this.prisma.tenancy.findFirst({
        where: { userId, status: 'ACTIVE' },
        select: { id: true },
      });
      if (active) {
        throw new ConflictException(
          'You still have an active tenancy. Ask your owner to move you out first, then delete your account.',
        );
      }
    } else {
      // OWNER: any live (non-archived) tenancy — active or still invited —
      // means real people depend on this account. Wind them down first.
      const live = await this.prisma.tenancy.findFirst({
        where: {
          room: { house: { ownerId: userId } },
          status: { not: 'ARCHIVED' },
        },
        select: { id: true },
      });
      if (live) {
        throw new ConflictException(
          'Your houses still have active or invited tenancies. Move tenants out and cancel open invites first, then delete your account.',
        );
      }
    }

    const now = new Date();
    await this.prisma.$transaction(async (tx) => {
      await tx.user.update({
        where: { id: userId },
        data: {
          active: false,
          deletedAt: now,
          email: deletedEmailTombstone(userId),
          // Not a valid bcrypt hash — can never match any password again.
          passwordHash: 'deleted',
          name: 'Deleted user',
          phone: null,
          avatarPath: null,
          permanentAddress: null,
          idType: null,
          idNumber: null,
          emailVerifiedAt: null,
          mustChangePassword: false,
        },
      });
      // Every session and push target dies with the account.
      await tx.refreshToken.deleteMany({ where: { userId } });
      await tx.deviceToken.deleteMany({ where: { userId } });
      // One-time codes are keyed to the (now tombstoned) email — dead weight.
      await tx.passwordResetCode.deleteMany({ where: { userId } });
      await tx.emailVerificationCode.deleteMany({ where: { userId } });
      // Notifications are only visible to this user and may carry names.
      await tx.notification.deleteMany({ where: { userId } });
      // Audit row is atomic with the deletion (self-service: actor = target).
      await appendAudit(tx, {
        actorId: userId,
        action: 'DELETE_ACCOUNT',
        targetType: 'User',
        targetId: userId,
        metadata: { role: user.role },
      });
    });

    // DB no longer references the avatar blob — reclaim it (best-effort; the
    // uploads primitive logs failures instead of throwing).
    if (user.avatarPath) await this.uploads.deleteImage(user.avatarPath);
  }

  async me(userId: string) {
    const user = await this.prisma.user.findUniqueOrThrow({
      where: { id: userId },
      select: {
        id: true,
        role: true,
        email: true,
        name: true,
        phone: true,
        mustChangePassword: true,
        emailVerifiedAt: true,
        avatarPath: true,
        permanentAddress: true,
        idType: true,
        idNumber: true,
      },
    });
    // Same additive treatment as mustChangePassword: clients get a boolean.
    const { emailVerifiedAt, ...profile } = user;
    return { ...profile, emailVerified: emailVerifiedAt !== null };
  }

  /**
   * Store a fresh verification code (SHA-256 hash only, 15-minute expiry,
   * superseding any outstanding unused one) and email it — the exact
   * forgot-password mail pattern: env-gated SMTP, dev log fallback, and a
   * delivery hiccup is logged, never thrown.
   */
  private async issueEmailVerification(userId: string, emailAddr: string) {
    const code = randomInt(0, 1_000_000).toString().padStart(6, '0');
    await this.prisma.$transaction([
      this.prisma.emailVerificationCode.deleteMany({
        where: { userId, usedAt: null },
      }),
      this.prisma.emailVerificationCode.create({
        data: {
          userId,
          codeHash: this.hashToken(code),
          expiresAt: new Date(Date.now() + VERIFY_CODE_TTL_MS),
        },
      }),
    ]);

    if (this.email.enabled) {
      try {
        await this.email.send(emailAddr, {
          subject: 'Your StayNa email verification code',
          text:
            `Your email verification code is ${code}. It expires in 15 minutes.\n\n` +
            `If you didn't create a StayNa account, you can ignore this email.`,
        });
      } catch (e) {
        this.logger.error(
          `Failed to send verification email: ${(e as Error).message}`,
        );
      }
    } else if (process.env.NODE_ENV !== 'production') {
      this.logger.warn(
        `SMTP disabled — email verification code for ${emailAddr}: ${code}`,
      );
    }
  }

  private async buildAuthResponse(
    user: User,
    tx: Prisma.TransactionClient = this.prisma,
  ) {
    const tokens = await this.issueTokens(user, tx);
    return {
      user: {
        id: user.id,
        role: user.role,
        email: user.email,
        name: user.name,
        phone: user.phone,
        // Additive: clients that ignore it keep working; clients that read it
        // force a change-password prompt after an admin-issued temp password.
        mustChangePassword: user.mustChangePassword,
        // Additive, same pattern: soft email-verification state. Clients may
        // show a banner/prompt; nothing is ever blocked on it server-side.
        emailVerified: user.emailVerifiedAt !== null,
      },
      ...tokens,
    };
  }

  private async issueTokens(
    user: User,
    tx: Prisma.TransactionClient = this.prisma,
  ): Promise<TokenPair> {
    const accessToken = await this.jwtService.signAsync(
      { sub: user.id, role: user.role },
      {
        secret: this.config.getOrThrow<string>('JWT_ACCESS_SECRET'),
        expiresIn: Number(this.config.get('JWT_ACCESS_TTL_SECONDS', 900)),
      },
    );

    const refreshToken = randomBytes(48).toString('hex');
    const ttlDays = Number(this.config.get('JWT_REFRESH_TTL_DAYS', 30));
    await tx.refreshToken.create({
      data: {
        userId: user.id,
        tokenHash: this.hashToken(refreshToken),
        expiresAt: new Date(Date.now() + ttlDays * 24 * 60 * 60 * 1000),
      },
    });

    return { accessToken, refreshToken };
  }

  private hashToken(token: string): string {
    return createHash('sha256').update(token).digest('hex');
  }
}
