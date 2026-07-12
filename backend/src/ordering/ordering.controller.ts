import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  Query,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import {
  CurrentUser,
  type AuthUser,
} from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { CursorPageQueryDto } from '../common/pagination';
import { CatalogService } from './catalog.service';
import { OrdersService } from './orders.service';
import {
  CreateCatalogItemDto,
  DeclineOrderDto,
  PlaceOrderDto,
  SetOrderingDto,
  UpdateCatalogItemDto,
} from './dto/ordering.dto';

@ApiTags('ordering')
@ApiBearerAuth()
@Controller()
export class OrderingController {
  constructor(
    private readonly catalog: CatalogService,
    private readonly orders: OrdersService,
  ) {}

  // --- Owner: catalog + house toggle ---
  @Roles(Role.OWNER)
  @Patch('houses/:houseId/ordering')
  setOrdering(
    @CurrentUser() u: AuthUser,
    @Param('houseId') houseId: string,
    @Body() dto: SetOrderingDto,
  ) {
    return this.catalog.setHouseOrdering(u.id, houseId, dto.enabled);
  }

  @Roles(Role.OWNER)
  @Get('houses/:houseId/catalog')
  listCatalog(
    @CurrentUser() u: AuthUser,
    @Param('houseId') houseId: string,
    @Query() query: CursorPageQueryDto,
  ) {
    return this.catalog.listForHouse(u.id, houseId, query);
  }

  @Roles(Role.OWNER)
  @Post('houses/:houseId/catalog')
  createItem(
    @CurrentUser() u: AuthUser,
    @Param('houseId') houseId: string,
    @Body() dto: CreateCatalogItemDto,
  ) {
    return this.catalog.createItem(u.id, houseId, dto);
  }

  @Roles(Role.OWNER)
  @Patch('catalog/:itemId')
  updateItem(
    @CurrentUser() u: AuthUser,
    @Param('itemId') itemId: string,
    @Body() dto: UpdateCatalogItemDto,
  ) {
    return this.catalog.updateItem(u.id, itemId, dto);
  }

  @Roles(Role.OWNER)
  @Delete('catalog/:itemId')
  archiveItem(@CurrentUser() u: AuthUser, @Param('itemId') itemId: string) {
    return this.catalog.archiveItem(u.id, itemId);
  }

  // --- Owner: order inbox + actions ---
  @Roles(Role.OWNER)
  @Get('houses/:houseId/orders')
  ownerOrders(
    @CurrentUser() u: AuthUser,
    @Param('houseId') houseId: string,
    @Query() query: CursorPageQueryDto,
  ) {
    return this.orders.listForHouse(u.id, houseId, query);
  }

  @Roles(Role.OWNER)
  @Post('orders/:id/confirm')
  confirm(@CurrentUser() u: AuthUser, @Param('id') id: string) {
    return this.orders.confirm(u.id, id);
  }

  @Roles(Role.OWNER)
  @Post('orders/:id/decline')
  decline(
    @CurrentUser() u: AuthUser,
    @Param('id') id: string,
    @Body() dto: DeclineOrderDto,
  ) {
    return this.orders.decline(u.id, id, dto.reason);
  }

  @Roles(Role.OWNER)
  @Post('orders/:id/fulfill')
  fulfill(@CurrentUser() u: AuthUser, @Param('id') id: string) {
    return this.orders.fulfill(u.id, id);
  }

  @Roles(Role.OWNER)
  @Post('orders/:id/refund')
  refund(@CurrentUser() u: AuthUser, @Param('id') id: string) {
    return this.orders.refund(u.id, id);
  }

  // --- Tenant: catalog + order + track ---
  @Roles(Role.TENANT)
  @Get('tenancies/:tenancyId/catalog')
  tenantCatalog(
    @CurrentUser() u: AuthUser,
    @Param('tenancyId') tenancyId: string,
    @Query() query: CursorPageQueryDto,
  ) {
    return this.catalog.listAvailableForTenancy(u, tenancyId, query);
  }

  @Roles(Role.TENANT)
  @Post('tenancies/:tenancyId/orders')
  place(
    @CurrentUser() u: AuthUser,
    @Param('tenancyId') tenancyId: string,
    @Body() dto: PlaceOrderDto,
  ) {
    return this.orders.placeOrder(u, tenancyId, dto);
  }

  @Roles(Role.TENANT)
  @Get('tenancies/:tenancyId/orders')
  myOrders(
    @CurrentUser() u: AuthUser,
    @Param('tenancyId') tenancyId: string,
    @Query() query: CursorPageQueryDto,
  ) {
    return this.orders.listForTenancy(u, tenancyId, query);
  }

  // --- Shared cancel (role + state authorized in the service) ---
  @Roles(Role.OWNER, Role.TENANT)
  @Post('orders/:id/cancel')
  cancel(@CurrentUser() u: AuthUser, @Param('id') id: string) {
    return this.orders.cancel(u, id);
  }
}
