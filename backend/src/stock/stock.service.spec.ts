import { ConflictException } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { StockService } from './stock.service';

describe('StockService', () => {
  it('returns already_applied when a stock log replay has the same external id', async () => {
    const tx = {
      stockLog: {
        findFirst: jest.fn().mockResolvedValue({ id: 'existing-log' }),
      },
    };
    const prisma = {
      $transaction: jest.fn(async (callback: (client: typeof tx) => unknown) =>
        callback(tx),
      ),
    };
    const service = new StockService(prisma as any);

    const result = await service.applySyncedLog(
      {
        id: 'external-1',
        product_id: 'product-1',
        change_type: 'in',
        quantity_change: 5,
      },
      { id: 'user-1', role: 'KASIR' } as any,
    );

    expect(result).toEqual({
      id: 'external-1',
      applied: false,
      conflict: 'already_applied',
    });
  });

  it('rejects a concurrent stock mutation when optimistic update count is zero', async () => {
    const tx = {
      stockLog: { findFirst: jest.fn().mockResolvedValue(null), create: jest.fn() },
      product: {
        findFirst: jest.fn().mockResolvedValue({
          id: 'product-1',
          stock: new Prisma.Decimal(10),
        }),
        updateMany: jest.fn().mockResolvedValue({ count: 0 }),
      },
    };
    const prisma = {
      $transaction: jest.fn(async (callback: (client: typeof tx) => unknown) =>
        callback(tx),
      ),
    };
    const service = new StockService(prisma as any);

    await expect(
      service.applySyncedLog(
        {
          id: 'external-2',
          product_id: 'product-1',
          change_type: 'in',
          quantity_change: 5,
        },
        { id: 'user-1', role: 'KASIR' } as any,
      ),
    ).rejects.toBeInstanceOf(ConflictException);
  });
});
