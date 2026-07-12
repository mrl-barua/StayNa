import { Body, Controller, Get, Patch, Query, StreamableFile } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { manilaToday } from '../bills/manila-date';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { ArrearsQueryDto } from './dto/arrears.dto';
import { PatchEmailSubscriptionDto } from './dto/email-subscription.dto';
import { PnlQueryDto } from './dto/pnl.dto';
import { RevenueQueryDto } from './dto/revenue.dto';
import { renderArrearsCsv, renderPnlCsv, renderRevenueCsv } from './reports-csv';
import { renderArrearsPdf } from './reports-pdf';
import { renderArrearsXlsx, renderPnlXlsx, renderRevenueXlsx } from './reports-xlsx';
import { ReportsService } from './reports.service';

const XLSX_MIME =
  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

@ApiTags('reports')
@ApiBearerAuth()
@Roles(Role.OWNER)
@Controller('reports')
export class ReportsController {
  constructor(private readonly reports: ReportsService) {}

  @Get('email-subscription')
  @ApiOperation({
    summary:
      'Whether this owner is opted into the monthly emailed report exports',
  })
  getEmailSubscription(@CurrentUser() u: AuthUser) {
    return this.reports.getEmailSubscription(u.id);
  }

  @Patch('email-subscription')
  @ApiOperation({
    summary:
      'Opt in/out of the monthly emailed report exports (revenue + arrears ' +
      "XLSX, sent on the 1st of each month to Pro owners' inboxes)",
  })
  setEmailSubscription(
    @CurrentUser() u: AuthUser,
    @Body() dto: PatchEmailSubscriptionDto,
  ) {
    return this.reports.setEmailSubscription(u.id, dto.enabled);
  }

  @Get('arrears')
  @ApiOperation({ summary: "A Pro owner's arrears aging (collections worklist)" })
  arrears(@CurrentUser() u: AuthUser, @Query() query: ArrearsQueryDto) {
    return this.reports.arrears(u.id, query.houseId);
  }

  @Get('arrears.pdf')
  @ApiOperation({ summary: "A Pro owner's arrears aging as a PDF" })
  async arrearsPdf(
    @CurrentUser() u: AuthUser,
    @Query() query: ArrearsQueryDto,
  ): Promise<StreamableFile> {
    const report = await this.reports.arrears(u.id, query.houseId);
    const date = manilaToday().toISOString().slice(0, 10);
    const buffer = await renderArrearsPdf(report, date);
    return new StreamableFile(buffer, {
      type: 'application/pdf',
      disposition: `attachment; filename="arrears-aging-${date}.pdf"`,
    });
  }

  @Get('arrears.csv')
  @ApiOperation({ summary: "A Pro owner's arrears aging as a CSV" })
  async arrearsCsv(
    @CurrentUser() u: AuthUser,
    @Query() query: ArrearsQueryDto,
  ): Promise<StreamableFile> {
    const report = await this.reports.arrears(u.id, query.houseId);
    const date = manilaToday().toISOString().slice(0, 10);
    const buffer = Buffer.from(renderArrearsCsv(report), 'utf8');
    return new StreamableFile(buffer, {
      type: 'text/csv',
      disposition: `attachment; filename="arrears-aging-${date}.csv"`,
    });
  }

  @Get('arrears.xlsx')
  @ApiOperation({ summary: "A Pro owner's arrears aging as an XLSX" })
  async arrearsXlsx(
    @CurrentUser() u: AuthUser,
    @Query() query: ArrearsQueryDto,
  ): Promise<StreamableFile> {
    const report = await this.reports.arrears(u.id, query.houseId);
    const date = manilaToday().toISOString().slice(0, 10);
    const buffer = await renderArrearsXlsx(report);
    return new StreamableFile(buffer, {
      type: XLSX_MIME,
      disposition: `attachment; filename="arrears-aging-${date}.xlsx"`,
    });
  }

  @Get('revenue')
  @ApiOperation({
    summary:
      "A Pro owner's revenue + occupancy trend, bucketed by Manila month",
  })
  async revenue(@CurrentUser() u: AuthUser, @Query() query: RevenueQueryDto) {
    const report = await this.reports.revenue(u.id, query);
    // Per-house breakdown is redundant (and was never asked for) once the
    // caller has already filtered to one house.
    if (query.houseId) {
      const { houses: _houses, ...rest } = report;
      return rest;
    }
    return report;
  }

  @Get('revenue.csv')
  @ApiOperation({ summary: "A Pro owner's revenue report as a CSV" })
  async revenueCsv(
    @CurrentUser() u: AuthUser,
    @Query() query: RevenueQueryDto,
  ): Promise<StreamableFile> {
    const report = await this.reports.revenue(u.id, query);
    const buffer = Buffer.from(renderRevenueCsv(report), 'utf8');
    return new StreamableFile(buffer, {
      type: 'text/csv',
      disposition: `attachment; filename="revenue-${report.period.from}-to-${report.period.to}.csv"`,
    });
  }

  @Get('revenue.xlsx')
  @ApiOperation({ summary: "A Pro owner's revenue report as an XLSX" })
  async revenueXlsx(
    @CurrentUser() u: AuthUser,
    @Query() query: RevenueQueryDto,
  ): Promise<StreamableFile> {
    const report = await this.reports.revenue(u.id, query);
    const buffer = await renderRevenueXlsx(report);
    return new StreamableFile(buffer, {
      type: XLSX_MIME,
      disposition: `attachment; filename="revenue-${report.period.from}-to-${report.period.to}.xlsx"`,
    });
  }

  @Get('pnl')
  @ApiOperation({
    summary: "A Pro owner's profit & loss (revenue - expenses = net), bucketed by Manila month",
  })
  async pnl(@CurrentUser() u: AuthUser, @Query() query: PnlQueryDto) {
    const report = await this.reports.pnl(u.id, query);
    // Per-house breakdown is redundant once the caller has already filtered
    // to one house — mirrors ReportsController.revenue.
    if (query.houseId) {
      const { houses: _houses, ...rest } = report;
      return rest;
    }
    return report;
  }

  @Get('pnl.csv')
  @ApiOperation({ summary: "A Pro owner's P&L report as a CSV" })
  async pnlCsv(
    @CurrentUser() u: AuthUser,
    @Query() query: PnlQueryDto,
  ): Promise<StreamableFile> {
    const report = await this.reports.pnl(u.id, query);
    const buffer = Buffer.from(renderPnlCsv(report), 'utf8');
    return new StreamableFile(buffer, {
      type: 'text/csv',
      disposition: `attachment; filename="pnl-${report.period.from}-to-${report.period.to}.csv"`,
    });
  }

  @Get('pnl.xlsx')
  @ApiOperation({ summary: "A Pro owner's P&L report as an XLSX" })
  async pnlXlsx(
    @CurrentUser() u: AuthUser,
    @Query() query: PnlQueryDto,
  ): Promise<StreamableFile> {
    const report = await this.reports.pnl(u.id, query);
    const buffer = await renderPnlXlsx(report);
    return new StreamableFile(buffer, {
      type: XLSX_MIME,
      disposition: `attachment; filename="pnl-${report.period.from}-to-${report.period.to}.xlsx"`,
    });
  }
}
