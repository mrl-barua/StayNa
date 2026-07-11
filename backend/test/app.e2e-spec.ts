import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import request from 'supertest';
import { DueDateRemindersCron } from '../src/bills/due-date-reminders.cron';
import { RentBillsCron } from '../src/bills/rent-bills.cron';
import { TemplateBillsCron } from '../src/bills/template-bills.cron';
import { AppModule } from './../src/app.module';
import { applyGlobalPrefix } from './helpers/prefix';

describe('App (e2e)', () => {
  let app: INestApplication;

  beforeAll(async () => {
    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    })
      .overrideProvider(RentBillsCron)
      .useValue({})
      .overrideProvider(DueDateRemindersCron)
      .useValue({})
      .overrideProvider(TemplateBillsCron)
      .useValue({})
      .compile();

    app = moduleFixture.createNestApplication();
    applyGlobalPrefix(app);
    app.useGlobalPipes(new ValidationPipe({ whitelist: true, transform: true }));
    await app.init();
  });

  afterAll(async () => {
    await app.close();
  });

  it('GET /health → 200 with the database up', async () => {
    const res = await request(app.getHttpServer()).get('/health').expect(200);
    expect(res.body).toEqual({ status: 'ok', db: 'up' });
  });

  it('GET /auth/me without a token → 401', () => {
    return request(app.getHttpServer()).get('/v1/auth/me').expect(401);
  });
});
