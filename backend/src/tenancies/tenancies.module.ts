import { Module } from '@nestjs/common';
import { RoomsModule } from '../rooms/rooms.module';
import { TenanciesController } from './tenancies.controller';
import { TenanciesService } from './tenancies.service';

@Module({
  imports: [RoomsModule],
  controllers: [TenanciesController],
  providers: [TenanciesService],
})
export class TenanciesModule {}
