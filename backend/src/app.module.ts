import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { APP_GUARD } from '@nestjs/core';
import { ScheduleModule } from '@nestjs/schedule';
import { ThrottlerGuard, ThrottlerModule } from '@nestjs/throttler';
import { AdminModule } from './admin/admin.module';
import { AppController } from './app.controller';
import { AppService } from './app.service';
import { AuthModule } from './auth/auth.module';
import { BillsModule } from './bills/bills.module';
import { BrandingModule } from './branding/branding.module';
import { JwtAuthGuard } from './common/guards/jwt-auth.guard';
import { RolesGuard } from './common/guards/roles.guard';
import { DashboardModule } from './dashboard/dashboard.module';
import { GuestsModule } from './guests/guests.module';
import { HousesModule } from './houses/houses.module';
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
import { WaitlistModule } from './waitlist/waitlist.module';

@Module({
  imports: [
    ConfigModule.forRoot({ isGlobal: true }),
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
  ],
  controllers: [AppController],
  providers: [
    AppService,
    // ThrottlerGuard first so request floods are rejected before auth/role work.
    { provide: APP_GUARD, useClass: ThrottlerGuard },
    { provide: APP_GUARD, useClass: JwtAuthGuard },
    { provide: APP_GUARD, useClass: RolesGuard },
  ],
})
export class AppModule {}
