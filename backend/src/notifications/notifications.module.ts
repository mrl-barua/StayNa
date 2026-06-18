import { Global, Module } from '@nestjs/common';
import { EmailDriver } from './delivery/email.driver';
import { PushDriver } from './delivery/push.driver';
import { NotificationDeliveryService } from './notification-delivery.service';
import { NotificationsController } from './notifications.controller';
import { NotificationsService } from './notifications.service';

// Global: notifications are a cross-cutting concern emitted from bills, payments,
// tickets, guests, auth and the crons — exporting the service app-wide avoids
// importing this module into every feature module.
@Global()
@Module({
  controllers: [NotificationsController],
  providers: [
    NotificationsService,
    NotificationDeliveryService,
    PushDriver,
    EmailDriver,
  ],
  exports: [NotificationsService],
})
export class NotificationsModule {}
