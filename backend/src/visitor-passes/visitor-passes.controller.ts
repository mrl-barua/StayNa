import { Body, Controller, Get, Param, Post, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import {
  CreateVisitorPassDto,
  DenyVisitorPassDto,
  ListOwnerVisitorPassesQueryDto,
  ListVisitorPassesQueryDto,
} from './dto/visitor-passes.dto';
import { VisitorPassesService } from './visitor-passes.service';

@ApiTags('visitor-passes')
@ApiBearerAuth()
@Controller('visitor-passes')
export class VisitorPassesController {
  constructor(private readonly visitorPassesService: VisitorPassesService) {}

  @Roles(Role.TENANT)
  @Post()
  @ApiOperation({ summary: 'Request a visitor pass under my active tenancy' })
  create(@CurrentUser() user: AuthUser, @Body() dto: CreateVisitorPassDto) {
    return this.visitorPassesService.create(user.id, dto);
  }

  @Roles(Role.TENANT)
  @Get('me')
  @ApiOperation({
    summary:
      "The logged-in tenant's visitor passes (newest first, cursor-paginated)",
  })
  myPasses(
    @CurrentUser() user: AuthUser,
    @Query() query: ListVisitorPassesQueryDto,
  ) {
    return this.visitorPassesService.listForTenant(user.id, query);
  }

  @Roles(Role.OWNER)
  @Get('owner')
  @ApiOperation({
    summary: 'Visitor passes across my houses (newest first, cursor-paginated)',
  })
  list(
    @CurrentUser() user: AuthUser,
    @Query() query: ListOwnerVisitorPassesQueryDto,
  ) {
    return this.visitorPassesService.listForOwner(user.id, query);
  }

  @Roles(Role.TENANT)
  @Post(':id/cancel')
  @ApiOperation({ summary: 'Withdraw my still-pending visitor pass' })
  cancel(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.visitorPassesService.cancel(user.id, id);
  }

  @Roles(Role.OWNER)
  @Post(':id/approve')
  @ApiOperation({ summary: 'Approve a pending visitor pass' })
  approve(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.visitorPassesService.approve(user.id, id);
  }

  @Roles(Role.OWNER)
  @Post(':id/deny')
  @ApiOperation({ summary: 'Deny a pending visitor pass (optional note)' })
  deny(
    @CurrentUser() user: AuthUser,
    @Param('id') id: string,
    @Body() dto: DenyVisitorPassDto,
  ) {
    return this.visitorPassesService.deny(user.id, id, dto);
  }
}
