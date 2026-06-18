import { Module } from '@nestjs/common';
import { StatementsModule } from '../statements/statements.module';
import { AdminController } from './admin.controller';
import { AdminService } from './admin.service';

@Module({
  imports: [StatementsModule],
  controllers: [AdminController],
  providers: [AdminService],
})
export class AdminModule {}