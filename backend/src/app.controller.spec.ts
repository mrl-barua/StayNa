import { ServiceUnavailableException } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { AppController } from './app.controller';
import { AppService } from './app.service';
import { PrismaService } from './prisma/prisma.service';

async function build(queryRaw: jest.Mock): Promise<AppController> {
  const app: TestingModule = await Test.createTestingModule({
    controllers: [AppController],
    providers: [
      AppService,
      { provide: PrismaService, useValue: { $queryRaw: queryRaw } },
    ],
  }).compile();
  return app.get<AppController>(AppController);
}

describe('AppController.health', () => {
  it('reports ok when the database responds', async () => {
    const controller = await build(jest.fn().mockResolvedValue([{ ok: 1 }]));
    await expect(controller.health()).resolves.toEqual({
      status: 'ok',
      db: 'up',
    });
  });

  it('throws 503 when the database is unreachable', async () => {
    const controller = await build(
      jest.fn().mockRejectedValue(new Error('connection refused')),
    );
    await expect(controller.health()).rejects.toBeInstanceOf(
      ServiceUnavailableException,
    );
  });
});
