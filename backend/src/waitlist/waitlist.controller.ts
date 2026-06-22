import { Body, Controller, Post } from '@nestjs/common';
import { ApiOperation, ApiTags } from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';
import { Public } from '../common/decorators/public.decorator';
import { CreateWaitlistLeadDto } from './dto/waitlist.dto';
import { WaitlistService } from './waitlist.service';

@ApiTags('waitlist')
@Controller('waitlist')
export class WaitlistController {
  constructor(private readonly waitlistService: WaitlistService) {}

  // Public + abuse-prone: same per-route throttle as the auth endpoints
  // (5 requests / minute). The web marketing site forwards leads here.
  @Public()
  @Throttle({ default: { limit: 5, ttl: 60000 } })
  @Post()
  @ApiOperation({ summary: 'Submit a waitlist lead (deduped by email)' })
  submit(@Body() dto: CreateWaitlistLeadDto) {
    return this.waitlistService.submit(dto);
  }
}
