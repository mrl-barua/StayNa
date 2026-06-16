import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  Param,
  Patch,
  Post,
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
import { CreateGuestDto, UpdateGuestDto } from './dto/guests.dto';
import { GuestsService } from './guests.service';

@ApiTags('guests')
@ApiBearerAuth()
@Controller()
export class GuestsController {
  constructor(private readonly guestsService: GuestsService) {}

  @Roles(Role.OWNER)
  @Post('tenancies/:tenancyId/guests')
  @UseInterceptors(
    FileInterceptor('photo', { limits: { fileSize: IMAGE_MAX_BYTES } }),
  )
  @ApiConsumes('multipart/form-data')
  @ApiBody({
    schema: {
      type: 'object',
      required: ['name'],
      properties: {
        name: { type: 'string', example: 'Maria Santos' },
        feeAmount: { type: 'number', example: 500 },
        photo: { type: 'string', format: 'binary' },
      },
    },
  })
  @ApiOperation({ summary: 'Add a guest to a tenancy (optional photo)' })
  add(
    @CurrentUser() user: AuthUser,
    @Param('tenancyId') tenancyId: string,
    @Body() dto: CreateGuestDto,
    @UploadedFile() photo?: Express.Multer.File,
  ) {
    return this.guestsService.add(user.id, tenancyId, dto, photo);
  }

  @Roles(Role.OWNER)
  @Get('tenancies/:tenancyId/guests')
  @ApiOperation({ summary: 'List active guests on a tenancy' })
  list(@CurrentUser() user: AuthUser, @Param('tenancyId') tenancyId: string) {
    return this.guestsService.listForTenancy(user.id, tenancyId);
  }

  @Roles(Role.OWNER)
  @Patch('guests/:id')
  @ApiOperation({ summary: "Update a guest's name or fee snapshot" })
  update(
    @CurrentUser() user: AuthUser,
    @Param('id') id: string,
    @Body() dto: UpdateGuestDto,
  ) {
    return this.guestsService.update(user.id, id, dto);
  }

  @Roles(Role.OWNER)
  @Delete('guests/:id')
  @HttpCode(204)
  @ApiOperation({ summary: 'Remove a guest (frees the slot, stops the fee)' })
  remove(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.guestsService.remove(user.id, id);
  }
}
