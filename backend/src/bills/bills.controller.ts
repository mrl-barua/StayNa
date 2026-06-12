import { Body, Controller, Get, Param, Post } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { BillsService } from './bills.service';
import { CreateExtraBillDto } from './dto/bills.dto';

@ApiTags('bills')
@ApiBearerAuth()
@Controller()
export class BillsController {
  constructor(private readonly billsService: BillsService) {}

  @Roles(Role.OWNER)
  @Post('tenancies/:tenancyId/bills')
  @ApiOperation({ summary: 'Add a one-off charge (electricity, water, ...)' })
  createExtra(
    @CurrentUser() user: AuthUser,
    @Param('tenancyId') tenancyId: string,
    @Body() dto: CreateExtraBillDto,
  ) {
    return this.billsService.createExtra(user.id, tenancyId, dto);
  }

  @Roles(Role.OWNER)
  @Get('tenancies/:tenancyId/bills')
  @ApiOperation({ summary: "A tenancy's bills with derived status" })
  listForTenancy(
    @CurrentUser() user: AuthUser,
    @Param('tenancyId') tenancyId: string,
  ) {
    return this.billsService.listForTenancy(user.id, tenancyId);
  }

  @Roles(Role.TENANT)
  @Get('bills/me')
  @ApiOperation({ summary: "The logged-in tenant's bills" })
  myBills(@CurrentUser() user: AuthUser) {
    return this.billsService.myBills(user.id);
  }

  @Roles(Role.OWNER, Role.TENANT)
  @Get('bills/:id')
  @ApiOperation({ summary: 'Bill detail with payment history' })
  detail(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.billsService.detail(user, id);
  }
}
