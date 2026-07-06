import { NotFoundException } from '@nestjs/common';
import {
  DeleteObjectCommand,
  GetObjectCommand,
  PutObjectCommand,
  S3Client,
} from '@aws-sdk/client-s3';
import { mockClient } from 'aws-sdk-client-mock';
import { existsSync } from 'fs';
import { mkdtemp, readFile } from 'fs/promises';
import { tmpdir } from 'os';
import { join } from 'path';
import { Readable } from 'stream';
import { LocalDiskStorageDriver, S3StorageDriver } from './storage';

const drain = async (stream: Readable): Promise<Buffer> => {
  const chunks: Buffer[] = [];
  for await (const chunk of stream) chunks.push(Buffer.from(chunk as Buffer));
  return Buffer.concat(chunks);
};

describe('LocalDiskStorageDriver', () => {
  let root: string;
  let driver: LocalDiskStorageDriver;

  beforeEach(async () => {
    root = await mkdtemp(join(tmpdir(), 'stayna-uploads-'));
    driver = new LocalDiskStorageDriver(root);
  });

  it('round-trips a put then getStream', async () => {
    const body = Buffer.from('hello-proof');
    await driver.put('proofs/a.jpg', body, 'image/jpeg');
    expect(await readFile(join(root, 'proofs', 'a.jpg'))).toEqual(body);
    expect(await drain(await driver.getStream('proofs/a.jpg'))).toEqual(body);
  });

  it('throws NotFound for a missing key', async () => {
    await expect(driver.getStream('proofs/missing.jpg')).rejects.toBeInstanceOf(
      NotFoundException,
    );
  });

  it('refuses path traversal outside the root', async () => {
    await expect(driver.getStream('../../etc/passwd')).rejects.toBeInstanceOf(
      NotFoundException,
    );
  });

  it('delete() removes a stored blob', async () => {
    await driver.put('avatars/a.jpg', Buffer.from('x'), 'image/jpeg');
    await driver.delete('avatars/a.jpg');
    expect(existsSync(join(root, 'avatars', 'a.jpg'))).toBe(false);
  });

  it('delete() of a missing key is a silent no-op (idempotent)', async () => {
    await expect(driver.delete('avatars/missing.jpg')).resolves.toBeUndefined();
  });

  it('delete() refuses path traversal outside the root', async () => {
    await expect(driver.delete('../../etc/passwd')).rejects.toBeInstanceOf(
      NotFoundException,
    );
  });
});

describe('S3StorageDriver', () => {
  const s3Mock = mockClient(S3Client);
  let driver: S3StorageDriver;

  beforeEach(() => {
    s3Mock.reset();
    driver = new S3StorageDriver('stayna-uploads', 'ap-southeast-1');
  });

  it('puts an object with key, body and content type', async () => {
    s3Mock.on(PutObjectCommand).resolves({});
    await driver.put('proofs/a.jpg', Buffer.from('x'), 'image/jpeg');
    const call = s3Mock.commandCalls(PutObjectCommand)[0];
    expect(call.args[0].input).toMatchObject({
      Bucket: 'stayna-uploads',
      Key: 'proofs/a.jpg',
      ContentType: 'image/jpeg',
    });
  });

  it('streams an object body back', async () => {
    s3Mock
      .on(GetObjectCommand)
      .resolves({ Body: Readable.from(Buffer.from('img')) as never });
    expect(await drain(await driver.getStream('proofs/a.jpg'))).toEqual(
      Buffer.from('img'),
    );
  });

  it('maps a missing object to NotFound', async () => {
    s3Mock
      .on(GetObjectCommand)
      .rejects(Object.assign(new Error('NoSuchKey'), { name: 'NoSuchKey' }));
    await expect(driver.getStream('proofs/x.jpg')).rejects.toBeInstanceOf(
      NotFoundException,
    );
  });

  it('delete() sends a DeleteObject for the key', async () => {
    s3Mock.on(DeleteObjectCommand).resolves({});
    await driver.delete('proofs/a.jpg');
    const call = s3Mock.commandCalls(DeleteObjectCommand)[0];
    expect(call.args[0].input).toMatchObject({
      Bucket: 'stayna-uploads',
      Key: 'proofs/a.jpg',
    });
  });
});
