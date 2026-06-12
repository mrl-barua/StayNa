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

  @Patch(':id')
  @ApiOperation({ summary: 'Update a boarding house' })
  update(
    @CurrentUser() user: AuthUser,
    @Param('id') id: string,
    @Body() dto: UpdateHouseDto,
  ) {
    return this.housesService.update(user.id, id, dto);
  }
}
