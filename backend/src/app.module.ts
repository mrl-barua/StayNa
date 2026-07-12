import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { APP_GUARD } from '@nestjs/core';
import { ScheduleModule } from '@nestjs/schedule';
import { ThrottlerModule } from '@nestjs/throttler';
import { AdminModule } from './admin/admin.module';
import { AppController } from './app.controller';
import { AppService } from './app.service';
import { AuthModule } from './auth/auth.module';
import { BillsModule } from './bills/bills.module';
import { BrandingModule } from './branding/branding.module';
import { AppThrottlerGuard } from './common/guards/app-throttler.guard';
import { JwtAuthGuard } from './common/guards/jwt-auth.guard';
import { validateEnv } from './env.validation';
import { RolesGuard } from './common/guards/roles.guard';
import { DashboardModule } from './dashboard/dashboard.module';
import { ExpensesModule } from './expenses/expenses.module';
import { GuestsModule } from './guests/guests.module';
import { HouseRulesModule } from './house-rules/house-rules.module';
import { HousesModule } from './houses/houses.module';
import { MaintenanceModule } from './maintenance/maintenance.module';
import { MetaModule } from './meta/meta.module';
import { NotificationsModule } from './notifications/notifications.module';
import { PaymentsModule } from './payments/payments.module';
import { PrismaModule } from './prisma/prisma.module';
import { ProfilesModule } from './profiles/profiles.module';
import { RoomsModule } from './rooms/rooms.module';
import { StatementsModule } from './statements/statements.module';
import { TenanciesModule } from './tenancies/tenancies.module';
import { TicketsModule } from './tickets/tickets.module';
import { UploadsModule } from './uploads/uploads.module';
import { OrderingModule } from './ordering/ordering.module';
import { ReportsModule } from './reports/reports.module';
import { VisitorPassesModule } from './visitor-passes/visitor-passes.module';
import { WaitlistModule } from './waitlist/waitlist.module';

@Module({
  imports: [
    // Fail fast at boot on a missing DATABASE_URL/JWT_ACCESS_SECRET or a
    // template placeholder secret left in a production .env.
    ConfigModule.forRoot({ isGlobal: true, validate: validateEnv }),
    // Auth endpoints are tightened per-route via @Throttle; everything else gets
    // this generous default. In-memory store is fine for the single API instance.
    ThrottlerModule.forRoot([{ name: 'default', ttl: 60000, limit: 120 }]),
    ScheduleModule.forRoot(),
    PrismaModule,
    AuthModule,
    AdminModule,
    BrandingModule,
    DashboardModule,
    HousesModule,
    RoomsModule,
    TenanciesModule,
    UploadsModule,
    BillsModule,
    PaymentsModule,
    TicketsModule,
    NotificationsModule,
    GuestsModule,
    ProfilesModule,
    StatementsModule,
    WaitlistModule,
    OrderingModule,
    ReportsModule,
    MaintenanceModule,
    MetaModule,
    HouseRulesModule,
    VisitorPassesModule,
    ExpensesModule,
  ],
  controllers: [AppController],
  providers: [
    AppService,
    // Throttler first so request floods are rejected before auth/role work.
    // AppThrottlerGuard keys the credential endpoints by account email (see
    // its doc comment) and everything else by IP, exactly like the stock guard.
    { provide: APP_GUARD, useClass: AppThrottlerGuard },
    { provide: APP_GUARD, useClass: JwtAuthGuard },
    { provide: APP_GUARD, useClass: RolesGuard },
  ],
})
export class AppModule {}
