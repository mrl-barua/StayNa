import { Body, Controller, Get, Param, Post } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { RequestDowngradeDto, RequestUpgradeDto } from './dto/subscription.dto';
import { SubscriptionService } from './subscription.service';

@ApiTags('subscription')
@ApiBearerAuth()
@Roles(Role.OWNER)
@Controller('subscription')
export class SubscriptionController {
  constructor(private readonly subscription: SubscriptionService) {}

  @Get()
  @ApiOperation({
    summary: 'My current tier, caps, and usage (for the upsell)',
  })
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

  @Post('downgrade-request')
  @ApiOperation({ summary: 'Request a tier downgrade — notifies the admin' })
  requestDowngrade(
    @CurrentUser() user: AuthUser,
    @Body() dto: RequestDowngradeDto,
  ) {
    return this.subscription.requestDowngrade(user.id, dto);
  }

  @Post('cancel')
  @ApiOperation({
    summary: 'Cancel the subscription at period end (auto-downgrades to FREE)',
  })
  cancelSubscription(@CurrentUser() user: AuthUser) {
    return this.subscription.cancelSubscription(user.id);
  }

  @Post('resume')
  @ApiOperation({ summary: 'Resume a subscription set to cancel at period end' })
  resumeSubscription(@CurrentUser() user: AuthUser) {
    return this.subscription.resumeSubscription(user.id);
  }

  @Post('houses/:houseId/lock')
  @ApiOperation({ summary: 'Lock a vacant house to stay within the plan cap' })
  lockHouse(@CurrentUser() user: AuthUser, @Param('houseId') houseId: string) {
    return this.subscription.lockHouse(user.id, houseId);
  }

  @Post('houses/:houseId/unlock')
  @ApiOperation({ summary: 'Unlock a house (cap-gated)' })
  unlockHouse(
    @CurrentUser() user: AuthUser,
    @Param('houseId') houseId: string,
  ) {
    return this.subscription.unlockHouse(user.id, houseId);
  }

  @Post('rooms/:roomId/lock')
  @ApiOperation({ summary: 'Lock a vacant room to stay within the plan cap' })
  lockRoom(@CurrentUser() user: AuthUser, @Param('roomId') roomId: string) {
    return this.subscription.lockRoom(user.id, roomId);
  }

  @Post('rooms/:roomId/unlock')
  @ApiOperation({
    summary: 'Unlock a room (cap-gated, house must be unlocked)',
  })
  unlockRoom(@CurrentUser() user: AuthUser, @Param('roomId') roomId: string) {
    return this.subscription.unlockRoom(user.id, roomId);
  }
}
