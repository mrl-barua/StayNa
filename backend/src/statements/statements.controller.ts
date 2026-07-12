import {
  Controller,
  Get,
  Param,
  Query,
  StreamableFile,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiQuery, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { renderSoaPdf } from './soa-pdf';
import { StatementsService } from './statements.service';

@ApiTags('statements')
@ApiBearerAuth()
@Roles(Role.OWNER, Role.TENANT, Role.ADMIN)
@Controller('tenancies')
export class StatementsController {
  constructor(private readonly statements: StatementsService) {}

  @Get(':id/soa')
  @ApiQuery({ name: 'from', required: false, example: '2026-01-01' })
  @ApiQuery({ name: 'to', required: false, example: '2026-06-30' })
  @ApiOperation({ summary: "A tenancy's statement of account (ledger JSON)" })
  soa(
    @CurrentUser() user: AuthUser,
    @Param('id') id: string,
    @Query('from') from?: string,
    @Query('to') to?: string,
  ) {
    return this.statements.buildStatement(user, id, from, to);
  }

  @Get(':id/soa.pdf')
  @ApiQuery({ name: 'from', required: false, example: '2026-01-01' })
  @ApiQuery({ name: 'to', required: false, example: '2026-06-30' })
  @ApiOperation({ summary: "A tenancy's statement of account as a PDF" })
  async soaPdf(
    @CurrentUser() user: AuthUser,
    @Param('id') id: string,
    @Query('from') from?: string,
    @Query('to') to?: string,
  ): Promise<StreamableFile> {
    const data = await this.statements.buildStatement(user, id, from, to);
    const buffer = await renderSoaPdf(data);
    const filename = `soa-${data.period.from}-to-${data.period.to}.pdf`;
    return new StreamableFile(buffer, {
      type: 'application/pdf',
      disposition: `attachment; filename="${filename}"`,
    });
  }

  /**
   * A tenant's own statement, NOT tier-gated — the free-tier counterpart to
   * `soa.pdf`, mirroring how `payments/:id/receipt.pdf` stays free regardless
   * of the owner's plan. Method-level @Roles overrides the class-level list
   * (RolesGuard uses getAllAndOverride), so only Role.TENANT reaches this —
   * a separate route/service path rather than widening `soa.pdf`'s gate.
   */
  @Roles(Role.TENANT)
  @Get(':id/statement.pdf')
  @ApiQuery({ name: 'from', required: false, example: '2026-01-01' })
  @ApiQuery({ name: 'to', required: false, example: '2026-06-30' })
  @ApiOperation({
    summary: "A tenant's own statement as a PDF (free, not Pro-gated)",
  })
  async myStatementPdf(
    @CurrentUser() user: AuthUser,
    @Param('id') id: string,
    @Query('from') from?: string,
    @Query('to') to?: string,
  ): Promise<StreamableFile> {
    const data = await this.statements.myStatement(user.id, id, from, to);
    const buffer = await renderSoaPdf(data);
    const filename = `statement-${data.period.from}-to-${data.period.to}.pdf`;
    return new StreamableFile(buffer, {
      type: 'application/pdf',
      disposition: `inline; filename="${filename}"`,
    });
  }
}
