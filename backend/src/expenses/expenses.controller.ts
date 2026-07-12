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
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import {
  CurrentUser,
  type AuthUser,
} from '../common/decorators/current-user.decorator';
import { Roles } from '../common/decorators/roles.decorator';
import {
  CreateExpenseDto,
  ListExpensesQueryDto,
  UpdateExpenseDto,
} from './dto/expenses.dto';
import { ExpensesService } from './expenses.service';

@ApiTags('expenses')
@ApiBearerAuth()
@Roles(Role.OWNER)
@Controller()
export class ExpensesController {
  constructor(private readonly expenses: ExpensesService) {}

  @Post('houses/:houseId/expenses')
  @ApiOperation({ summary: 'Record a house expense (repairs, utilities, ...)' })
  create(
    @CurrentUser() user: AuthUser,
    @Param('houseId') houseId: string,
    @Body() dto: CreateExpenseDto,
  ) {
    return this.expenses.create(user.id, houseId, dto);
  }

  @Get('houses/:houseId/expenses')
  @ApiOperation({
    summary:
      "A house's expense log, newest incurred first (cursor-paginated, optional category/date filters)",
  })
  list(
    @CurrentUser() user: AuthUser,
    @Param('houseId') houseId: string,
    @Query() query: ListExpensesQueryDto,
  ) {
    return this.expenses.list(user.id, houseId, query);
  }

  @Patch('expenses/:id')
  @ApiOperation({ summary: 'Update an expense (category, amount, date, note)' })
  update(
    @CurrentUser() user: AuthUser,
    @Param('id') id: string,
    @Body() dto: UpdateExpenseDto,
  ) {
    return this.expenses.update(user.id, id, dto);
  }

  @Delete('expenses/:id')
  @ApiOperation({ summary: 'Delete an expense' })
  remove(@CurrentUser() user: AuthUser, @Param('id') id: string) {
    return this.expenses.remove(user.id, id);
  }
}
