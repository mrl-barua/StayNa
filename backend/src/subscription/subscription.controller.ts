import { Body, Controller, Get, Post } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { RequestUpgradeDto } from './dto/subscription.dto';
import { SubscriptionService } from './subscription.service';

@ApiTags('subscription')
@ApiBearerAuth()
@Roles(Role.OWNER)
@Controller('subscription')
export class SubscriptionController {
  constructor(private readonly subscription: SubscriptionService) {}

  @Get()
  @ApiOperation({ summary: 'My current tier, caps, and usage (for the upsell)' })
  mine(@CurrentUser() user: AuthUser) {
    return this.subscription.getOwnerSubscription(user.id);
  }

  @Post('upgrade-request')
  @ApiOperation({ summary: 'Request a tier upgrade — notifies the admin' })
  requestUpgrade(
    @CurrentUser() user: AuthUser,
    @Body() dto: RequestUpgradeDto,
  ) {
    return this.subscription.requestUpgrade(user.id, dto);
  }
}
