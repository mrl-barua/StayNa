import { Body, Controller, Get, Param, Post, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { CursorPageQueryDto } from '../common/pagination';
import { BillsService } from './bills.service';
import {
  CreateExtraBillDto,
  OwnerBillsQueryDto,
  VoidBillDto,
} from './dto/bills.dto';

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
  @ApiOperation({
    summary: "The logged-in tenant's bills (cursor-paginated)",
  })
  myBills(@CurrentUser() user: AuthUser, @Query() query: CursorPageQueryDto) {
    return this.billsService.myBills(user.id, query);
  }

  @Roles(Role.OWNER)
  @Get('bills/owner')
  @ApiOperation({
    summary:
      "All bills across the owner's tenancies (filterable by status, due-date range and house; cursor-paginated)",
  })
  listForOwner(@CurrentUser() user: AuthUser, @Query() query: OwnerBillsQueryDto) {
    return this.billsService.listForOwner(user.id, query);
  }

  @Roles(Role.OWNER, Role.TENANT)
  @Get('bills/:id')
  @ApiOperation({ summary: 'Bill detail with payment history' })
  detail(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.billsService.detail(user, id);
  }

  @Roles(Role.OWNER)
  @Post('bills/:id/void')
  @ApiOperation({
    summary:
      'Void a bill. The bill and its payments drop out of the ledger/SOA; ' +
      'pending submissions are auto-rejected. Correct a mistake via void + re-create.',
  })
  voidBill(
    @CurrentUser() user: AuthUser,
    @Param('id') id: string,
    @Body() dto: VoidBillDto,
  ) {
    return this.billsService.voidBill(user.id, id, dto);
  }
}
