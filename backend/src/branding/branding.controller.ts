import { Body, Controller, Get, Put } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { UpdateBrandingDto } from './dto/branding.dto';
import { BrandingService } from './branding.service';

@ApiTags('branding')
@ApiBearerAuth()
@Controller('branding')
export class BrandingController {
  constructor(private readonly brandingService: BrandingService) {}

  // Ownership is implicit: both routes act on the authenticated owner's id,
  // there is no :id param, so an owner can only ever read/write their own brand.
  @Roles(Role.OWNER)
  @Get('me')
  @ApiOperation({ summary: "Get the owner's app brand (preset + optional accent)" })
  me(@CurrentUser() user: AuthUser) {
    return this.brandingService.getForOwner(user.id);
  }

  @Roles(Role.OWNER)
  @Put('me')
  @ApiOperation({ summary: "Replace the owner's app brand" })
  update(@CurrentUser() user: AuthUser, @Body() dto: UpdateBrandingDto) {
    return this.brandingService.upsertForOwner(user.id, dto);
  }
}
