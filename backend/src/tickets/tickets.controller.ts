import {
  Body,
  Controller,
  Get,
  Param,
  Post,
  Query,
  UploadedFiles,
  UseInterceptors,
} from '@nestjs/common';
import { FilesInterceptor } from '@nestjs/platform-express';
import {
  ApiBearerAuth,
  ApiBody,
  ApiConsumes,
  ApiOperation,
  ApiTags,
} from '@nestjs/swagger';
import { Role, TicketCategory } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { IMAGE_MAX_BYTES } from '../uploads/uploads.service';
import {
  AddCommentDto,
  CreateTicketDto,
  ListOwnerTicketsQueryDto,
  ListTicketsQueryDto,
  UpdateTicketStatusDto,
} from './dto/tickets.dto';
import { TicketsService } from './tickets.service';

export const TICKET_MAX_PHOTOS = 3;

@ApiTags('tickets')
@ApiBearerAuth()
@Controller('tickets')
export class TicketsController {
  constructor(private readonly ticketsService: TicketsService) {}

  @Roles(Role.TENANT)
  @Post()
  @UseInterceptors(
    FilesInterceptor('photos', TICKET_MAX_PHOTOS, {
      limits: { fileSize: IMAGE_MAX_BYTES },
    }),
  )
  @ApiConsumes('multipart/form-data')
  @ApiBody({
    schema: {
      type: 'object',
      required: ['category', 'title', 'description'],
      properties: {
        category: { type: 'string', enum: Object.values(TicketCategory) },
        title: { type: 'string', example: 'Leaking faucet' },
        description: { type: 'string' },
        photos: {
          type: 'array',
          items: { type: 'string', format: 'binary' },
          maxItems: TICKET_MAX_PHOTOS,
        },
      },
    },
  })
  @ApiOperation({ summary: 'File a ticket with optional photos' })
  create(
    @CurrentUser() user: AuthUser,
    @Body() dto: CreateTicketDto,
    @UploadedFiles() photos?: Express.Multer.File[],
  ) {
    return this.ticketsService.create(user.id, dto, photos ?? []);
  }

  @Roles(Role.TENANT)
  @Get('me')
  @ApiOperation({
    summary: "The logged-in tenant's tickets (newest first, cursor-paginated)",
  })
  myTickets(
    @CurrentUser() user: AuthUser,
    @Query() query: ListTicketsQueryDto,
  ) {
    return this.ticketsService.listForTenant(user.id, query);
  }

  @Roles(Role.OWNER)
  @Get()
  @ApiOperation({
    summary: 'Tickets across my houses (newest first, cursor-paginated)',
  })
  list(
    @CurrentUser() user: AuthUser,
    @Query() query: ListOwnerTicketsQueryDto,
  ) {
    return this.ticketsService.listForOwner(user.id, query);
  }

  @Roles(Role.OWNER, Role.TENANT)
  @Get(':id')
  @ApiOperation({ summary: 'Ticket detail with photos and comment thread' })
  detail(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.ticketsService.detail(user, id);
  }

  @Roles(Role.OWNER)
  @Post(':id/status')
  @ApiOperation({ summary: 'Move a ticket through its lifecycle' })
  updateStatus(
    @CurrentUser() user: AuthUser,
    @Param('id') id: string,
    @Body() dto: UpdateTicketStatusDto,
  ) {
    return this.ticketsService.updateStatus(user.id, id, dto);
  }

  @Roles(Role.OWNER, Role.TENANT)
  @Post(':id/comments')
  @ApiOperation({ summary: 'Comment on a ticket' })
  addComment(
    @CurrentUser() user: AuthUser,
    @Param('id') id: string,
    @Body() dto: AddCommentDto,
  ) {
    return this.ticketsService.addComment(user, id, dto);
  }
}
