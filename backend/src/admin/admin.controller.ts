import {
  Body,
  Controller,
  Get,
  Param,
  Patch,
  Post,
  Query,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiOperation,
  ApiQuery,
  ApiTags,
} from '@nestjs/swagger';
import { OrderStatus, Role, UpgradeRequestStatus } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { AdminService } from './admin.service';
import {
  CreateAdminDto,
  CreateOwnerDto,
  ListAuditLogsQueryDto,
  ListOwnerOrdersQueryDto,
  ListOwnersQueryDto,
  ListWaitlistQueryDto,
  LookupInviteCodeQueryDto,
  SetSubscriptionDto,
  UpdateOwnerDto,
} from './dto/admin.dto';

@ApiTags('admin')
@ApiBearerAuth()
@Roles(Role.ADMIN)
@Controller('admin')
export class AdminController {
  constructor(private readonly admin: AdminService) {}

  @Get('stats')
  @ApiOperation({
    summary:
      'Platform KPI counts (owners/houses/tenants/tenancies/bills/upgrades)',
  })
  stats() {
    return this.admin.getStats();
  }

  @Get('owners')
  @ApiOperation({
    summary:
      'List owners (search + status/tier filters + sort + paginated) with their house count',
  })
  listOwners(@Query() query: ListOwnersQueryDto) {
    return this.admin.listOwners(query);
  }

  @Post('owners')
  @ApiOperation({ summary: 'Create an owner (returns a one-time password)' })
  createOwner(@CurrentUser() user: AuthUser, @Body() dto: CreateOwnerDto) {
    return this.admin.createOwner(dto, user.id);
  }

  @Patch('owners/:id')
  @ApiOperation({
    summary: "Edit an owner's name/email/phone (phone: null clears it)",
  })
  updateOwner(
    @CurrentUser() user: AuthUser,
    @Param('id') id: string,
    @Body() dto: UpdateOwnerDto,
  ) {
    return this.admin.updateOwner(id, dto, user.id);
  }

  @Get('owners/overdue')
  @ApiOperation({
    summary: 'Owners on a paid tier whose payment has lapsed',
  })
  overdueOwners() {
    return this.admin.listOverdueOwners();
  }

  @Get('owners/:id/detail')
  @ApiOperation({
    summary: "An owner's houses → rooms → tenancies + payments summary",
  })
  ownerDetail(@Param('id') id: string) {
    return this.admin.getOwnerDetail(id);
  }

  @Post('owners/:id/reset-password')
  @ApiOperation({ summary: "Reset an owner's password (one-time plaintext)" })
  resetPassword(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.admin.resetPassword(id, user.id);
  }

  @Post('owners/:id/deactivate')
  @ApiOperation({ summary: 'Suspend an owner (blocks login, kills sessions)' })
  deactivate(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.admin.setActive(id, false, user.id);
  }

  @Post('owners/:id/activate')
  @ApiOperation({ summary: 'Re-enable a suspended owner' })
  activate(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.admin.setActive(id, true, user.id);
  }

  @Patch('owners/:id/subscription')
  @ApiOperation({ summary: "Set an owner's tier and/or paid-through date" })
  setSubscription(
    @CurrentUser() user: AuthUser,
    @Param('id') id: string,
    @Body() dto: SetSubscriptionDto,
  ) {
    return this.admin.setSubscription(id, dto, user.id);
  }

  @Get('admins')
  @ApiOperation({
    summary:
      'List admin accounts, oldest first (each row flags isSelf for the caller)',
  })
  listAdmins(@CurrentUser() user: AuthUser) {
    return this.admin.listAdmins(user.id);
  }

  @Post('admins')
  @ApiOperation({
    summary: 'Create an admin account (returns a one-time password)',
  })
  createAdmin(@CurrentUser() user: AuthUser, @Body() dto: CreateAdminDto) {
    return this.admin.createAdmin(dto, user.id);
  }

  @Post('admins/:id/deactivate')
  @ApiOperation({
    summary: "Deactivate another admin's account (blocks login, kills sessions)",
  })
  deactivateAdmin(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.admin.setAdminActive(id, false, user.id);
  }

  @Post('admins/:id/activate')
  @ApiOperation({ summary: 'Re-enable a suspended admin account' })
  activateAdmin(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.admin.setAdminActive(id, true, user.id);
  }

  @Post('admins/:id/reset-password')
  @ApiOperation({
    summary: "Reset another admin's password (one-time plaintext)",
  })
  resetAdminPassword(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.admin.resetAdminPassword(id, user.id);
  }

  @Get('tenancies/:tenancyId/soa')
  @ApiQuery({ name: 'from', required: false, example: '2026-01-01' })
  @ApiQuery({ name: 'to', required: false, example: '2026-06-30' })
  @ApiOperation({
    summary: "Any tenancy's statement of account for support (admin-scoped)",
  })
  tenancySoa(
    @CurrentUser() user: AuthUser,
    @Param('tenancyId') tenancyId: string,
    @Query('from') from?: string,
    @Query('to') to?: string,
  ) {
    return this.admin.getTenancySoa(user.id, tenancyId, from, to);
  }

  @Get('audit-logs')
  @ApiOperation({
    summary: 'Admin action audit log (newest first, paginated)',
  })
  auditLogs(@Query() query: ListAuditLogsQueryDto) {
    return this.admin.listAuditLogs(query);
  }

  @Get('upgrade-requests')
  @ApiQuery({
    name: 'status',
    required: false,
    enum: UpgradeRequestStatus,
    description: 'Filter by status; defaults to PENDING. Pass ALL for both.',
  })
  @ApiOperation({ summary: 'List owner upgrade requests (PENDING by default)' })
  upgradeRequests(@Query('status') status?: string) {
    if (status === 'ALL') return this.admin.listUpgradeRequests();
    const filter =
      status && status in UpgradeRequestStatus
        ? (status as UpgradeRequestStatus)
        : UpgradeRequestStatus.PENDING;
    return this.admin.listUpgradeRequests(filter);
  }

  @Post('upgrade-requests/:id/handle')
  @ApiOperation({ summary: 'Mark an upgrade request as handled' })
  handleUpgradeRequest(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.admin.handleUpgradeRequest(id, user.id);
  }

  @Get('invite-codes')
  @ApiOperation({
    summary:
      'Look up an invite code for support (status + tenancy/house/owner)',
  })
  lookupInviteCode(@Query() query: LookupInviteCodeQueryDto) {
    return this.admin.lookupInviteCode(query.code);
  }

  @Post('invite-codes/:id/void')
  @ApiOperation({ summary: 'Void an unused invite code (expires it now)' })
  voidInviteCode(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.admin.voidInviteCode(id, user.id);
  }

  @Get('owners/:id/locks')
  @ApiOperation({
    summary:
      "An owner's houses/rooms lock state + occupancy, plus tier-cap context",
  })
  ownerLocks(@Param('id') id: string) {
    return this.admin.getOwnerLocks(id);
  }

  @Post('owners/:id/lock-over-cap')
  @ApiOperation({
    summary:
      "Lock all vacant over-cap houses/rooms for this owner at their current tier",
  })
  lockOverCap(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.admin.lockOverCap(id, user.id);
  }

  @Post('houses/:id/lock')
  @ApiOperation({ summary: 'Lock a vacant house (admin)' })
  lockHouse(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.admin.lockHouse(id, user.id);
  }

  @Post('houses/:id/unlock')
  @ApiOperation({ summary: 'Unlock a house (admin, cap-gated)' })
  unlockHouse(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.admin.unlockHouse(id, user.id);
  }

  @Post('rooms/:id/lock')
  @ApiOperation({ summary: 'Lock a vacant room (admin)' })
  lockRoom(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.admin.lockRoom(id, user.id);
  }

  @Post('rooms/:id/unlock')
  @ApiOperation({
    summary: 'Unlock a room (admin, cap-gated, house must be unlocked)',
  })
  unlockRoom(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.admin.unlockRoom(id, user.id);
  }

  @Get('owners/:id/orders')
  @ApiQuery({ name: 'status', required: false, enum: OrderStatus })
  @ApiQuery({ name: 'cursor', required: false })
  @ApiQuery({ name: 'limit', required: false })
  @ApiOperation({
    summary:
      "Read-only ordering visibility: an owner's orders across all houses, cursor-paginated with status counts (support/oversight)",
  })
  ownerOrders(
    @Param('id') id: string,
    @Query() query: ListOwnerOrdersQueryDto,
  ) {
    return this.admin.listOwnerOrders(id, query);
  }

  @Get('waitlist')
  @ApiOperation({
    summary:
      'List marketing-site access requests (PENDING by default, paginated)',
  })
  waitlist(@Query() query: ListWaitlistQueryDto) {
    return this.admin.listWaitlistLeads(query);
  }

  @Post('waitlist/:id/handle')
  @ApiOperation({ summary: 'Mark a waitlist lead as handled (idempotent)' })
  handleWaitlistLead(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.admin.handleWaitlistLead(id, user.id);
  }
}
