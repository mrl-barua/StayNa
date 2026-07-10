import { Controller, Get } from '@nestjs/common';
import { ApiOperation, ApiTags } from '@nestjs/swagger';
import { Public } from '../common/decorators/public.decorator';
import { MetaService } from './meta.service';

@ApiTags('meta')
@Controller('meta')
export class MetaController {
  constructor(private readonly metaService: MetaService) {}

  // Public: the app calls this before (and regardless of) sign-in. Cheap
  // env-var read with no DB work, so the generous global throttler default is
  // enough — no per-route @Throttle tightening like the credential endpoints.
  @Public()
  @Get('app-version')
  @ApiOperation({ summary: 'Minimum/latest app build gate (all null when unset)' })
  appVersion() {
    return this.metaService.appVersion();
  }
}
