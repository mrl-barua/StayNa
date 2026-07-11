import { ValidationPipe } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { NestFactory } from '@nestjs/core';
import { NestExpressApplication } from '@nestjs/platform-express';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import helmet from 'helmet';
import { AppModule } from './app.module';
import { AllExceptionsFilter } from './common/all-exceptions.filter';
import { HttpLoggerInterceptor } from './common/http-logger.interceptor';
import { requestId } from './common/request-id.middleware';
import { initSentry } from './common/sentry';

async function bootstrap() {
  // Initialize error reporting before anything else so early failures surface.
  initSentry();

  const app = await NestFactory.create<NestExpressApplication>(AppModule);
  const config = app.get(ConfigService);

  // Every API route lives under /v1 — a clean cutover (no legacy unprefixed
  // routes) since every consumer (mobile, admin BFF, web) ships from this
  // monorepo. /health is excluded: it's polled unprefixed by the
  // docker-compose healthcheck and isn't an API consumer.
  app.setGlobalPrefix('v1', { exclude: ['health'] });

  // Behind Caddy: trust the first proxy hop so req.ip is the real client IP
  // (X-Forwarded-For). Without this, rate-limiting would bucket every user
  // under Caddy's address.
  app.set('trust proxy', 1);

  // Baseline security headers on every response — including the streamed
  // image routes (FilesController), since middleware runs before any handler;
  // X-Content-Type-Options: nosniff is part of helmet's defaults. CSP is off
  // because it would break the Swagger UI's inline scripts in dev, and the API
  // itself serves no HTML.
  app.use(helmet({ contentSecurityPolicy: false }));

  // Let Nest run onModuleDestroy hooks (PrismaService.$disconnect) on
  // SIGTERM/SIGINT so in-flight queries end cleanly under docker stop/deploys.
  app.enableShutdownHooks();

  // Correlation id first so every downstream log line and error response carries
  // it; then structured JSON access logs (success) and consistent JSON errors.
  app.use(requestId);
  app.useGlobalInterceptors(new HttpLoggerInterceptor());
  app.useGlobalFilters(new AllExceptionsFilter());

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
