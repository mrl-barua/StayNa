import { Test, TestingModule } from '@nestjs/testing';
import { ConfigService } from '@nestjs/config';
import { IS_PUBLIC_KEY } from '../common/decorators/public.decorator';
import { MetaController } from './meta.controller';
import { MetaService } from './meta.service';

async function buildController(
  env: Record<string, string | undefined>,
): Promise<MetaController> {
  const module: TestingModule = await Test.createTestingModule({
    controllers: [MetaController],
    providers: [
      MetaService,
      { provide: ConfigService, useValue: { get: (key: string) => env[key] } },
    ],
  }).compile();
  return module.get<MetaController>(MetaController);
}

describe('MetaController GET /meta/app-version', () => {
  it('is @Public so the pre-login app can reach it past the JwtAuthGuard', () => {
    const isPublic = Reflect.getMetadata(
      IS_PUBLIC_KEY,
      MetaController.prototype.appVersion,
    ) as boolean | undefined;
    expect(isPublic).toBe(true);
  });

  it('answers all-null when the env vars are unset (no gate)', async () => {
    const controller = await buildController({});
    expect(controller.appVersion()).toEqual({
      minBuild: null,
      latestBuild: null,
      url: null,
    });
  });

  it('serves the configured gate values', async () => {
    const controller = await buildController({
      APP_MIN_BUILD: '5',
      APP_LATEST_BUILD: '12',
      APP_DOWNLOAD_URL: 'https://stayna.example/download',
    });
    expect(controller.appVersion()).toEqual({
      minBuild: 5,
      latestBuild: 12,
      url: 'https://stayna.example/download',
    });
  });
});
