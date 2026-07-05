import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  Param,
  Patch,
  Post,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import type { AuthUser } from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import {
  CreateRoomDto,
  CreateRoomItemDto,
  UpdateRoomDto,
  UpdateRoomItemDto,
} from './dto/rooms.dto';
import { RoomsService } from './rooms.service';

@ApiTags('rooms')
@ApiBearerAuth()
@Controller()
export class RoomsController {
  constructor(private readonly roomsService: RoomsService) {}

  @Roles(Role.OWNER)
  @Post('houses/:houseId/rooms')
  @ApiOperation({ summary: 'Add a room to a house' })
  create(
    @CurrentUser() user: AuthUser,
    @Param('houseId') houseId: string,
    @Body() dto: CreateRoomDto,
  ) {
    return this.roomsService.create(user.id, houseId, dto);
  }

  @Roles(Role.OWNER)
  @Get('houses/:houseId/rooms')
  @ApiOperation({ summary: 'List rooms in a house with occupancy' })
  listByHouse(
    @CurrentUser() user: AuthUser,
    @Param('houseId') houseId: string,
  ) {
    return this.roomsService.listByHouse(user.id, houseId);
  }

  @Roles(Role.TENANT)
  @Get('rooms/vacancies')
  @ApiOperation({
    summary:
      "Rooms with free slots in your owner's houses (availability + price only)",
  })
  vacancies(@CurrentUser() user: AuthUser) {
    return this.roomsService.vacancies(user.id);
  }

  @Roles(Role.OWNER)
  @Get('rooms/:id')
  @ApiOperation({ summary: 'Room detail: items, tenants, invites' })
  detail(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.roomsService.detail(user.id, id);
  }

  @Roles(Role.OWNER)
  @Patch('rooms/:id')
  @ApiOperation({ summary: 'Update a room' })
  update(
    @CurrentUser() user: AuthUser,
    @Param('id') id: string,
    @Body() dto: UpdateRoomDto,
  ) {
    return this.roomsService.update(user.id, id, dto);
  }

  @Roles(Role.OWNER)
  @Post('rooms/:id/archive')
  @ApiOperation({ summary: 'Archive an empty room' })
  archive(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.roomsService.archive(user.id, id);
  }

  @Roles(Role.OWNER)
  @Post('rooms/:id/lock')
  @ApiOperation({
    summary: 'Lock a room (freeze management; reduces active usage)',
  })
  lock(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.roomsService.lock(user.id, id);
  }

  @Roles(Role.OWNER)
  @Post('rooms/:id/unlock')
  @ApiOperation({
    summary: 'Unlock a room (reclaim an active slot, within cap)',
  })
  unlock(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.roomsService.unlock(user.id, id);
  }

  @Roles(Role.OWNER)
  @Post('rooms/:id/items')
  @ApiOperation({ summary: 'Add an inventory item to a room' })
  addItem(
    @CurrentUser() user: AuthUser,
    @Param('id') id: string,
    @Body() dto: CreateRoomItemDto,
  ) {
    return this.roomsService.addItem(user.id, id, dto);
  }

  @Roles(Role.OWNER)
  @Patch('room-items/:itemId')
  @ApiOperation({ summary: 'Update a room inventory item' })
  updateItem(
    @CurrentUser() user: AuthUser,
    @Param('itemId') itemId: string,
    @Body() dto: UpdateRoomItemDto,
  ) {
    return this.roomsService.updateItem(user.id, itemId, dto);
  }

  @Roles(Role.OWNER)
  @Delete('room-items/:itemId')
  @HttpCode(204)
  @ApiOperation({ summary: 'Remove a room inventory item' })
  removeItem(@CurrentUser() user: AuthUser, @Param('itemId') itemId: string) {
    return this.roomsService.removeItem(user.id, itemId);
  }
}
