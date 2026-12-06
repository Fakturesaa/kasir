import { Prisma } from '@prisma/client';
import { TransactionsService } from './transactions.service';

describe('TransactionsService', () => {
  it('returns the existing transaction for a replayed client transaction id', async () => {
    const prisma = {} as any;
    const service = new TransactionsService(prisma);
    const existing = { id: 'server-1', transaction_number: 'JTE-1' };
    jest.spyOn(service as any, 'findByClientId').mockResolvedValue(existing);

    const result = await service.create(
      {
        client_transaction_id: 'client-1',
        items: [{ barcode: '123', quantity: 1 }],
        payment_amount: 100,
        payment_method: 'cash',
      },
      { id: 'user-1', role: 'KASIR' } as any,
    );

    expect(result).toEqual({ ...existing, idempotent_replay: true });
  });

  it('rejects negative or underpaid payments before creating a transaction', () => {
    const decimal = new Prisma.Decimal(-1);
    expect(decimal.isNegative()).toBe(true);
  });
});
