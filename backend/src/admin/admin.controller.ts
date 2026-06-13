import { Body, Controller, Get, Param, Post } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Role } from '@prisma/client';
import { Roles } from '../common/decorators/roles.decorator';
import { AdminService } from './admin.service';
import { CreateOwnerDto } from './dto/admin.dto';

@ApiTags('admin')
@ApiBearerAuth()
@Roles(Role.ADMIN)
@Controller('admin')
export class AdminController {
  constructor(private readonly admin: AdminService) {}

  @Get('owners')
  @ApiOperation({ summary: 'List all owners with their house count' })
  listOwners() {
    return this.admin.listOwners();
  }

  @Post('owners')
  @ApiOperation({ summary: 'Create an owner (returns a one-time password)' })
  createOwner(@Body() dto: CreateOwnerDto) {
    return this.admin.createOwner(dto);
  }

  @Post('owners/:id/reset-password')
  @ApiOperation({ summary: "Reset an owner's password (one-time plaintext)" })
  resetPassword(@Param('id') id: string) {
    return this.admin.resetPassword(id);
  }

  @Post('owners/:id/deactivate')
  @ApiOperation({ summary: 'Suspend an owner (blocks login, kills sessions)' })
  deactivate(@Param('id') id: string) {
    return this.admin.setActive(id, false);
  }

  @Post('owners/:id/activate')
  @ApiOperation({ summary: 'Re-enable a suspended owner' })
  activate(@Param('id') id: string) {
    return this.admin.setActive(id, true);
  }
}
