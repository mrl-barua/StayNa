import {
  BadRequestException,
  Body,
  Controller,
  Get,
  Param,
  Post,
  Query,
  StreamableFile,
  UploadedFile,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import {
  ApiBearerAuth,
  ApiBody,
  ApiConsumes,
  ApiOperation,
  ApiTags,
} from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { IMAGE_MAX_BYTES } from '../uploads/uploads.service';
import {
  ListPaymentsQueryDto,
  RejectPaymentDto,
  SubmitPaymentDto,
} from './dto/payments.dto';
import { PaymentsService } from './payments.service';
import { renderReceiptPdf } from './receipt-pdf';

@ApiTags('payments')
@ApiBearerAuth()
@Controller()
export class PaymentsController {
  constructor(private readonly paymentsService: PaymentsService) {}

  @Roles(Role.TENANT)
  @Post('bills/:billId/payments')
  @UseInterceptors(
    FileInterceptor('proof', { limits: { fileSize: IMAGE_MAX_BYTES } }),
  )
  @ApiConsumes('multipart/form-data')
  @ApiBody({
    schema: {
      type: 'object',
      required: ['amount', 'proof'],
      properties: {
        amount: { type: 'number', example: 1500 },
        proof: { type: 'string', format: 'binary' },
      },
    },
  })
  @ApiOperation({ summary: 'Submit a payment with a proof photo' })
  submit(
    @CurrentUser() user: AuthUser,
    @Param('billId') billId: string,
    @Body() dto: SubmitPaymentDto,
    @UploadedFile() proof?: Express.Multer.File,
  ) {
    if (!proof) throw new BadRequestException('A proof photo is required');
    return this.paymentsService.submit(user.id, billId, dto, proof);
  }

  @Roles(Role.OWNER)
  @Get('payments')
  @ApiOperation({
    summary:
      'Payment submissions across my houses (newest first, cursor-paginated)',
  })
  list(@CurrentUser() user: AuthUser, @Query() query: ListPaymentsQueryDto) {
    return this.paymentsService.listForOwner(user.id, query);
  }

  @Roles(Role.OWNER, Role.ADMIN)
  @Get('payments/:id')
  @ApiOperation({
    summary:
      'One payment submission (owner-scoped; admin sees any) — resolves notification deep-links',
  })
  detail(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.paymentsService.detail(user, id);
  }

  @Roles(Role.OWNER, Role.TENANT, Role.ADMIN)
  @Get('payments/:id/receipt.pdf')
  @ApiOperation({
    summary:
      "A payment's receipt as a PDF (accepted payments only; owner/tenant/admin-scoped)",
  })
  async receiptPdf(
    @CurrentUser() user: AuthUser,
    @Param('id') id: string,
  ): Promise<StreamableFile> {
    const data = await this.paymentsService.receiptForUser(user, id);
    const buffer = await renderReceiptPdf(data);
    return new StreamableFile(buffer, {
      type: 'application/pdf',
      disposition: `inline; filename="receipt-${data.paymentId}.pdf"`,
    });
  }

  @Roles(Role.OWNER)
  @Post('payments/:id/accept')
  @ApiOperation({ summary: 'Accept a pending payment' })
  accept(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.paymentsService.accept(user.id, id);
  }

  @Roles(Role.OWNER)
  @Post('payments/:id/reject')
  @ApiOperation({ summary: 'Reject a pending payment (reason required)' })
  reject(
    @CurrentUser() user: AuthUser,
    @Param('id') id: string,
    @Body() dto: RejectPaymentDto,
  ) {
    return this.paymentsService.reject(user.id, id, dto);
  }
}
