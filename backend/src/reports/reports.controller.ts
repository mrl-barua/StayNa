import { Controller, Get, Query, StreamableFile } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { manilaToday } from '../bills/manila-date';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { ArrearsQueryDto } from './dto/arrears.dto';
import { RevenueQueryDto } from './dto/revenue.dto';
import { renderArrearsCsv, renderRevenueCsv } from './reports-csv';
import { renderArrearsPdf } from './reports-pdf';
import { renderArrearsXlsx, renderRevenueXlsx } from './reports-xlsx';
import { ReportsService } from './reports.service';

const XLSX_MIME =
  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

@ApiTags('reports')
@ApiBearerAuth()
@Roles(Role.OWNER)
@Controller('reports')
export class ReportsController {
  constructor(private readonly reports: ReportsService) {}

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
}
