import 'dotenv/config';
import { PrismaClient, UserRole } from '@prisma/client';
import * as bcrypt from 'bcryptjs';

const prisma = new PrismaClient();

async function seed(): Promise<void> {
  const username = process.env.SEED_ADMIN_USERNAME ?? 'admin';
  const password = process.env.SEED_ADMIN_PASSWORD;
  if (!password || password.length < 12) {
    throw new Error('SEED_ADMIN_PASSWORD harus disetel dan minimal 12 karakter');
  }
  const passwordHash = await bcrypt.hash(password, 12);
  const admin = await prisma.user.upsert({
    where: { username },
    update: {},
    create: {
      username,
      fullName: process.env.SEED_ADMIN_NAME ?? 'JTE Mart Administrator',
      passwordHash,
      role: UserRole.ADMIN,
    },
  });

  const examples = [
    { barcode: '8991002100011', name: 'Air Mineral 600ml', price: 4000, stock: 30, category: 'Minuman' },
    { barcode: '8991002100028', name: 'Mi Instan Goreng', price: 3500, stock: 24, category: 'Makanan' },
    { barcode: '8991002100035', name: 'Susu UHT 1L', price: 18000, stock: 12, category: 'Minuman' },
  ];

  for (const example of examples) {
    const product = await prisma.product.upsert({
      where: { barcode: example.barcode },
      update: {},
      create: {
        ...example,
        stock: 0,
        unit: 'pcs',
        costPrice: 0,
        minStock: 5,
      },
    });
    const seedLogId = `seed-initial-stock-${example.barcode}`;
    const existing = await prisma.stockLog.findFirst({
      where: { externalId: seedLogId },
    });
    if (!existing && product.stock.isZero() && example.stock > 0) {
      const newStock = example.stock;
      await prisma.$transaction([
        prisma.product.update({
          where: { id: product.id },
          data: { stock: newStock },
        }),
        prisma.stockLog.create({
          data: {
            externalId: seedLogId,
            productId: product.id,
            userId: admin.id,
            changeType: 'adjustment',
            quantityChange: newStock,
            previousStock: 0,
            newStock,
            note: 'Stok awal seed',
          },
        }),
      ]);
    }
  }
}

seed()
  .catch((error: unknown) => {
    console.error(error);
    process.exitCode = 1;
  })
  .finally(async () => prisma.$disconnect());
