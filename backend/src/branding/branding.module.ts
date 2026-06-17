import { Module } from '@nestjs/common';
import { BrandingController } from './branding.controller';
import { BrandingService } from './branding.service';

@Module({
  controllers: [BrandingController],
  providers: [BrandingService],
  // Exported so TenanciesService can embed the owner's brand in tenancies/me.
  exports: [BrandingService],
})
export class BrandingModule {}
