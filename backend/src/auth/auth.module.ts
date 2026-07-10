import { Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { UploadsModule } from '../uploads/uploads.module';
import { AuthController } from './auth.controller';
import { AuthService } from './auth.service';

@Module({
  // UploadsModule: account deletion reclaims the avatar blob.
  imports: [JwtModule.register({}), UploadsModule],
  controllers: [AuthController],
  providers: [AuthService],
  exports: [JwtModule],
})
export class AuthModule {}
