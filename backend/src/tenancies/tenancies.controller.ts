import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  Query,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import {
  ArchiveTenancyDto,
  CreateTenancyDto,
  ListInvitesQueryDto,
  ListTenanciesQueryDto,
  TransferTenancyDto,
  UpdateTenancyDto,
} from './dto/tenancies.dto';
import { TenanciesService } from './tenancies.service';

@ApiTags('tenancies')
@ApiBearerAuth()
@Controller()
export class TenanciesController {
  constructor(private readonly tenanciesService: TenanciesService) {}

  @Roles(Role.OWNER)
  @Post('rooms/:roomId/tenancies')
  @ApiOperation({ summary: 'Add a tenant to a room and issue an invite code' })
  create(
    @CurrentUser() user: AuthUser,
    @Param('roomId') roomId: string,
    @Body() dto: CreateTenancyDto,
  ) {
    return this.tenanciesService.create(user.id, roomId, dto);
  }

  @Roles(Role.OWNER)
  @Get('tenancies')
  @ApiOperation({
    summary: 'List tenancies across my houses (newest first, cursor-paginated)',
  })
  list(@CurrentUser() user: AuthUser, @Query() query: ListTenanciesQueryDto) {
    return this.tenanciesService.list(user.id, query);
  }

  // Declared before 'tenancies/:id' so 'invites' is never captured as an id.
  @Roles(Role.OWNER)
  @Get('tenancies/invites')
  @ApiOperation({
    summary:
      'List invite codes across my houses with derived status (active/used/expired)',
  })
  listInvites(
    @CurrentUser() user: AuthUser,
    @Query() query: ListInvitesQueryDto,
  ) {
    return this.tenanciesService.listInvites(user.id, query);
  }

  @Roles(Role.OWNER)
  @Delete('tenancies/invites/:inviteId')
  @ApiOperation({
    summary: 'Revoke an unused invite code (used codes are history and stay)',
  })
  revokeInvite(
    @CurrentUser() user: AuthUser,
    @Param('inviteId') inviteId: string,
  ) {
    return this.tenanciesService.revokeInvite(user.id, inviteId);
  }

  @Roles(Role.TENANT)
  @Get('tenancies/me')
  @ApiOperation({ summary: "The logged-in tenant's room, rent and inventory" })
  me(@CurrentUser() user: AuthUser) {
    return this.tenanciesService.me(user.id);
  }

  @Roles(Role.OWNER)
  @Get('tenancies/:id')
  @ApiOperation({ summary: 'Tenancy detail with active invite' })
  detail(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.tenanciesService.detail(user.id, id);
  }

  @Roles(Role.OWNER)
  @Patch('tenancies/:id')
  @ApiOperation({ summary: 'Update rent, due day or held amounts' })
  update(
    @CurrentUser() user: AuthUser,
    @Param('id') id: string,
    @Body() dto: UpdateTenancyDto,
  ) {
    return this.tenanciesService.update(user.id, id, dto);
  }

  @Roles(Role.OWNER)
  @Post('tenancies/:id/invite')
  @ApiOperation({ summary: 'Issue a fresh invite code (replaces unused ones)' })
  regenerateInvite(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.tenanciesService.regenerateInvite(user.id, id);
  }

  @Roles(Role.OWNER)
  @Post('tenancies/:id/transfer')
  @ApiOperation({
    summary:
      'Transfer the tenant to another room, prorating the rent by usage',
  })
  transfer(
    @CurrentUser() user: AuthUser,
    @Param('id') id: string,
    @Body() dto: TransferTenancyDto,
  ) {
    return this.tenanciesService.transfer(user.id, id, dto);
  }

  @Roles(Role.OWNER)
  @Post('tenancies/:id/archive')
  @ApiOperation({ summary: 'Move out: archive the tenancy, free the slot' })
  archive(
    @CurrentUser() user: AuthUser,
    @Param('id') id: string,
    @Body() dto: ArchiveTenancyDto,
  ) {
    return this.tenanciesService.archive(user.id, id, dto);
  }
}
