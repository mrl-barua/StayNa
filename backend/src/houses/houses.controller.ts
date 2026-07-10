import { Body, Controller, Get, Param, Patch, Post } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { CreateHouseDto, UpdateHouseDto } from './dto/houses.dto';
import { HousesService } from './houses.service';

@ApiTags('houses')
@ApiBearerAuth()
@Roles(Role.OWNER)
@Controller('houses')
export class HousesController {
  constructor(private readonly housesService: HousesService) {}

  @Post()
  @ApiOperation({ summary: 'Create a boarding house' })
  create(@CurrentUser() user: AuthUser, @Body() dto: CreateHouseDto) {
    return this.housesService.create(user.id, dto);
  }

  @Get()
  @ApiOperation({ summary: 'List my boarding houses with occupancy summary' })
  list(@CurrentUser() user: AuthUser) {
    return this.housesService.list(user.id);
  }

  @Get('overview')
  @ApiOperation({
    summary: 'My houses with their active rooms nested (one round-trip)',
  })
  overview(@CurrentUser() user: AuthUser) {
    return this.housesService.overview(user.id);
  }

  @Patch(':id')
  @ApiOperation({ summary: 'Update a boarding house' })
  update(
    @CurrentUser() user: AuthUser,
    @Param('id') id: string,
    @Body() dto: UpdateHouseDto,
  ) {
    return this.housesService.update(user.id, id, dto);
  }

  @Post(':id/archive')
  @ApiOperation({
    summary: 'Archive an empty house (409 while any tenant/guest remains)',
  })
  archive(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.housesService.archive(user.id, id);
  }

  @Post(':id/lock')
  @ApiOperation({
    summary: 'Lock a house (freeze management; reduces active usage)',
  })
  lock(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.housesService.lock(user.id, id);
  }

  @Post(':id/unlock')
  @ApiOperation({
    summary: 'Unlock a house (reclaim an active slot, within cap)',
  })
  unlock(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.housesService.unlock(user.id, id);
  }
}
