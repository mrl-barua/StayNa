import {
  Body,
  Controller,
  Param,
  Patch,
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
  UpdateOwnProfileDto,
  UpdateTenantProfileDto,
} from './dto/profiles.dto';
import { ProfilesService } from './profiles.service';

@ApiTags('profiles')
@ApiBearerAuth()
@Controller('profiles')
export class ProfilesController {
  constructor(private readonly profilesService: ProfilesService) {}

  @Roles(Role.OWNER, Role.TENANT)
  @Patch('me')
  @UseInterceptors(
    FileInterceptor('photo', { limits: { fileSize: IMAGE_MAX_BYTES } }),
  )
  @ApiConsumes('multipart/form-data')
  @ApiBody({
    schema: {
      type: 'object',
      properties: {
        name: { type: 'string', example: 'Maria Santos' },
        phone: { type: 'string', example: '+63 917 123 4567' },
        photo: { type: 'string', format: 'binary' },
      },
    },
  })
  @ApiOperation({ summary: 'Edit your own profile (name, phone, photo)' })
  updateMe(
    @CurrentUser() user: AuthUser,
    @Body() dto: UpdateOwnProfileDto,
    @UploadedFile() photo?: Express.Multer.File,
  ) {
    return this.profilesService.updateOwnProfile(user.id, dto, photo);
  }

  @Roles(Role.OWNER)
  @Patch('tenants/:tenancyId')
  @ApiOperation({
    summary: "Edit a tenant's owner-managed fields (address, ID)",
  })
  updateTenant(
    @CurrentUser() user: AuthUser,
    @Param('tenancyId') tenancyId: string,
    @Body() dto: UpdateTenantProfileDto,
  ) {
    return this.profilesService.updateTenantProfile(user.id, tenancyId, dto);
  }
}
