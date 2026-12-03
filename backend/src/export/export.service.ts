import { BadRequestException, Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';

@Injectable()
export class ExportService {
  constructor(private readonly prisma: PrismaService) {}

  async data(from?: Date, to?: Date) {
    if (from && to && from > to) {
      throw new BadRequestException('from harus lebih awal dari to');
    }
    const [products, transactions] = await Promise.all([
      this.prisma.product.findMany({
        where: { deletedAt: null },
        orderBy: { name: 'asc' },
      }),
      this.prisma.transaction.findMany({
        where: {
          deletedAt: null,
          ...(from || to
            ? {
                createdAt: {
                  ...(from ? { gte: from } : {}),
                  ...(to ? { lte: to } : {}),
                },
              }
            : {}),
        },
        include: {
          user: { select: { username: true, fullName: true } },
          items: true,
        },
        orderBy: { createdAt: 'desc' },
      }),
    ]);
    return {
      exported_at: new Date().toISOString(),
      products: products.map((product) => ({
        id: product.id,
        barcode: product.barcode,
        name: product.name,
        price: Number(product.price),
        stock: Number(product.stock),
        unit: product.unit,
        category: product.category,
        cost_price: Number(product.costPrice),
        min_stock: Number(product.minStock),
        is_active: product.isActive,
        created_at: product.createdAt,
        updated_at: product.updatedAt,
        deleted_at: product.deletedAt,
      })),
      transactions: transactions.map((transaction) => ({
        id: transaction.id,
        transaction_number: transaction.transactionNumber,
        user_id: transaction.userId,
        cashier: transaction.user.fullName,
        total: Number(transaction.total),
        payment_amount: Number(transaction.paymentAmount),
        change_amount: Number(transaction.changeAmount),
        payment_method: transaction.paymentMethod,
        note: transaction.note,
        created_at: transaction.createdAt,
        items: transaction.items.map((item) => ({
          product_id: item.productId,
          product_name: item.productName,
          barcode: item.barcode,
          quantity: Number(item.quantity),
          unit_price: Number(item.unitPrice),
          subtotal: Number(item.subtotal),
        })),
      })),
    };
  }
}
