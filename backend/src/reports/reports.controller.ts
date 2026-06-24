import { Controller, Get, StreamableFile } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { manilaToday } from '../bills/manila-date';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { renderArrearsCsv } from './reports-csv';
import { renderArrearsPdf } from './reports-pdf';
import { ReportsService } from './reports.service';

@ApiTags('reports')
@ApiBearerAuth()
@Roles(Role.OWNER)
@Controller('reports')
export class ReportsController {
  constructor(private readonly reports: ReportsService) {}

  @Get('arrears')
  @ApiOperation({ summary: "A Pro owner's arrears aging (collections worklist)" })
  arrears(@CurrentUser() u: AuthUser) {
    return this.reports.arrears(u.id);
  }

  @Get('arrears.pdf')
  @ApiOperation({ summary: "A Pro owner's arrears aging as a PDF" })
  async arrearsPdf(@CurrentUser() u: AuthUser): Promise<StreamableFile> {
    const report = await this.reports.arrears(u.id);
    const date = manilaToday().toISOString().slice(0, 10);
    const buffer = await renderArrearsPdf(report, date);
    return new StreamableFile(buffer, {
      type: 'application/pdf',
      disposition: `attachment; filename="arrears-aging-${date}.pdf"`,
    });
  }

  @Get('arrears.csv')
  @ApiOperation({ summary: "A Pro owner's arrears aging as a CSV" })
  async arrearsCsv(@CurrentUser() u: AuthUser): Promise<StreamableFile> {
    const report = await this.reports.arrears(u.id);
    const date = manilaToday().toISOString().slice(0, 10);
    const buffer = Buffer.from(renderArrearsCsv(report), 'utf8');
    return new StreamableFile(buffer, {
      type: 'text/csv',
      disposition: `attachment; filename="arrears-aging-${date}.csv"`,
    });
  }
}
