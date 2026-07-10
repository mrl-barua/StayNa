import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import {
  CurrentUser,
  type AuthUser,
} from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import { BillTemplatesService } from './bill-templates.service';
import {
  CreateBillTemplateDto,
  UpdateBillTemplateDto,
} from './dto/bill-templates.dto';

@ApiTags('bill-templates')
@ApiBearerAuth()
@Controller()
export class BillTemplatesController {
  constructor(private readonly templates: BillTemplatesService) {}

  @Roles(Role.OWNER)
  @Post('houses/:houseId/bill-templates')
  @ApiOperation({
    summary:
      'Create a recurring charge template (electricity, water, wifi, ...). ' +
      'House-wide by default; pass tenancyId to bill a single tenancy.',
  })
  create(
    @CurrentUser() user: AuthUser,
    @Param('houseId') houseId: string,
    @Body() dto: CreateBillTemplateDto,
  ) {
    return this.templates.create(user.id, houseId, dto);
  }

  @Roles(Role.OWNER)
  @Get('houses/:houseId/bill-templates')
  @ApiOperation({ summary: "A house's bill templates (inactive included)" })
  list(@CurrentUser() user: AuthUser, @Param('houseId') houseId: string) {
    return this.templates.listForHouse(user.id, houseId);
  }

  @Roles(Role.OWNER)
  @Patch('bill-templates/:id')
  @ApiOperation({
    summary: 'Update a bill template (description, amount, dueDay, active)',
  })
  update(
    @CurrentUser() user: AuthUser,
    @Param('id') id: string,
    @Body() dto: UpdateBillTemplateDto,
  ) {
    return this.templates.update(user.id, id, dto);
  }

  @Roles(Role.OWNER)
  @Delete('bill-templates/:id')
  @ApiOperation({
    summary:
      'Deactivate a bill template (stops monthly generation; already-issued bills are untouched)',
  })
  deactivate(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.templates.deactivate(user.id, id);
  }
}
