import {
  Body,
  Controller,
  Get,
  Param,
  Patch,
  Post,
  Query,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiQuery, ApiTags } from '@nestjs/swagger';
import { Role, UpgradeRequestStatus } from '@prisma/client';
import { Roles } from '../common/decorators/roles.decorator';
import { AdminService } from './admin.service';
import { CreateOwnerDto, SetSubscriptionDto } from './dto/admin.dto';

@ApiTags('admin')
@ApiBearerAuth()
@Roles(Role.ADMIN)
@Controller('admin')
export class AdminController {
  constructor(private readonly admin: AdminService) {}

  @Get('owners')
  @ApiOperation({ summary: 'List all owners with their house count' })
  listOwners() {
    return this.admin.listOwners();
  }

  @Post('owners')
  @ApiOperation({ summary: 'Create an owner (returns a one-time password)' })
  createOwner(@Body() dto: CreateOwnerDto) {
    return this.admin.createOwner(dto);
  }

  @Post('owners/:id/reset-password')
  @ApiOperation({ summary: "Reset an owner's password (one-time plaintext)" })
  resetPassword(@Param('id') id: string) {
    return this.admin.resetPassword(id);
  }

  @Post('owners/:id/deactivate')
  @ApiOperation({ summary: 'Suspend an owner (blocks login, kills sessions)' })
  deactivate(@Param('id') id: string) {
    return this.admin.setActive(id, false);
  }

  @Post('owners/:id/activate')
  @ApiOperation({ summary: 'Re-enable a suspended owner' })
  activate(@Param('id') id: string) {
    return this.admin.setActive(id, true);
  }

  @Get('owners/overdue')
  @ApiOperation({
    summary: 'Owners on a paid tier whose payment has lapsed',
  })
  overdueOwners() {
    return this.admin.listOverdueOwners();
  }

  @Patch('owners/:id/subscription')
  @ApiOperation({ summary: "Set an owner's tier and/or paid-through date" })
  setSubscription(@Param('id') id: string, @Body() dto: SetSubscriptionDto) {
    return this.admin.setSubscription(id, dto);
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
  handleUpgradeRequest(@Param('id') id: string) {
    return this.admin.handleUpgradeRequest(id);
  }
}
