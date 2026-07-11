import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  Put,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import {
  CurrentUser,
  type AuthUser,
} from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import {
  CreateHouseRuleDto,
  ReorderHouseRulesDto,
  UpdateHouseRuleDto,
} from './dto/house-rules.dto';
import { HouseRulesService } from './house-rules.service';

@ApiTags('house-rules')
@ApiBearerAuth()
@Controller()
export class HouseRulesController {
  constructor(private readonly rules: HouseRulesService) {}

  // --- Owner ---

  @Roles(Role.OWNER)
  @Get('houses/:houseId/rules')
  @ApiOperation({ summary: "A house's rules in display order" })
  list(@CurrentUser() user: AuthUser, @Param('houseId') houseId: string) {
    return this.rules.listForHouse(user.id, houseId);
  }

  @Roles(Role.OWNER)
  @Post('houses/:houseId/rules')
  @ApiOperation({
    summary: 'Add a house rule (appended at the end of the order)',
  })
  create(
    @CurrentUser() user: AuthUser,
    @Param('houseId') houseId: string,
    @Body() dto: CreateHouseRuleDto,
  ) {
    return this.rules.create(user.id, houseId, dto);
  }

  // Declared before ':ruleId' routes so 'reorder' is never captured as an id.
  @Roles(Role.OWNER)
  @Put('houses/:houseId/rules/reorder')
  @ApiOperation({
    summary:
      "Rewrite the display order — pass exactly the house's rule ids in the desired order",
  })
  reorder(
    @CurrentUser() user: AuthUser,
    @Param('houseId') houseId: string,
    @Body() dto: ReorderHouseRulesDto,
  ) {
    return this.rules.reorder(user.id, houseId, dto.ruleIds);
  }

  @Roles(Role.OWNER)
  @Patch('houses/:houseId/rules/:ruleId')
  @ApiOperation({ summary: "Update a rule's title/body" })
  update(
    @CurrentUser() user: AuthUser,
    @Param('houseId') houseId: string,
    @Param('ruleId') ruleId: string,
    @Body() dto: UpdateHouseRuleDto,
  ) {
    return this.rules.update(user.id, houseId, ruleId, dto);
  }

  @Roles(Role.OWNER)
  @Delete('houses/:houseId/rules/:ruleId')
  @ApiOperation({ summary: 'Delete a house rule' })
  remove(
    @CurrentUser() user: AuthUser,
    @Param('houseId') houseId: string,
    @Param('ruleId') ruleId: string,
  ) {
    return this.rules.remove(user.id, houseId, ruleId);
  }

  // --- Tenant ---

  @Roles(Role.TENANT)
  @Get('tenancies/me/house-rules')
  @ApiOperation({
    summary:
      "The house rules behind my ACTIVE tenancy, plus my acknowledgement state",
  })
  myRules(@CurrentUser() user: AuthUser) {
    return this.rules.rulesForMe(user.id);
  }

  @Roles(Role.TENANT)
  @Post('tenancies/me/house-rules/acknowledge')
  @ApiOperation({
    summary:
      'Acknowledge the house rules for my ACTIVE tenancy (idempotent — repeat calls return the original timestamp)',
  })
  acknowledge(@CurrentUser() user: AuthUser) {
    return this.rules.acknowledge(user.id);
  }
}
