import { ValidationPipe } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { NestFactory } from '@nestjs/core';
import { NestExpressApplication } from '@nestjs/platform-express';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import { AppModule } from './app.module';

async function bootstrap() {
  const app = await NestFactory.create<NestExpressApplication>(AppModule);
  const config = app.get(ConfigService);

  // Behind Caddy: trust the first proxy hop so req.ip is the real client IP
  // (X-Forwarded-For). Without this, rate-limiting would bucket every user
  // under Caddy's address.
  app.set('trust proxy', 1);

  // Pinned CORS: comma-separated allowlist via CORS_ORIGINS. The mobile app is a
  // native client (no Origin header) and admin/web call the API server-side, so
  // in practice this only needs browser origins. Unset → block all cross-origin.
  const corsOrigins = config.get<string>('CORS_ORIGINS');
  app.enableCors({
    origin: corsOrigins
      ? corsOrigins
          .split(',')
          .map((o) => o.trim())
          .filter(Boolean)
      : false,
    credentials: true,
  });

  app.useGlobalPipes(new ValidationPipe({ whitelist: true, transform: true }));

  // Swagger is dev-only by default: never expose the full API surface in
  // production unless SWAGGER_ENABLED is explicitly set to "true".
  const swaggerEnabled =
    config.get<string>('NODE_ENV') !== 'production' ||
    config.get<string>('SWAGGER_ENABLED') === 'true';
  if (swaggerEnabled) {
    const swaggerConfig = new DocumentBuilder()
      .setTitle('Boarding House API')
      .setVersion('1.0')
      .addBearerAuth()
      .build();
    SwaggerModule.setup(
      'docs',
      app,
      SwaggerModule.createDocument(app, swaggerConfig),
    );
  }

  await app.listen(process.env.PORT ?? 3000, '0.0.0.0');
}
bootstrap();
