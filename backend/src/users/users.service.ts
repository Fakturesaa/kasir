import {
  Injectable,
  NotFoundException,
  UnauthorizedException,
} from '@nestjs/common';
import * as bcrypt from 'bcryptjs';
import { PrismaService } from '../prisma/prisma.service';
import { ChangePasswordDto } from './users.dto';

@Injectable()
export class UsersService {
  constructor(private readonly prisma: PrismaService) {}

  async profile(id: string) {
    const user = await this.prisma.user.findFirst({
      where: { id, isActive: true, deletedAt: null },
      select: {
        id: true,
        username: true,
        fullName: true,
        role: true,
        createdAt: true,
        updatedAt: true,
      },
    });
    if (!user) throw new NotFoundException('User tidak ditemukan');
    return {
      ...user,
      full_name: user.fullName,
      created_at: user.createdAt,
      updated_at: user.updatedAt,
    };
  }

  async changePassword(id: string, input: ChangePasswordDto): Promise<void> {
    const user = await this.prisma.user.findUnique({ where: { id } });
    if (!user || !(await bcrypt.compare(input.current_password, user.passwordHash))) {
      throw new UnauthorizedException('Password saat ini tidak sesuai');
    }
    await this.prisma.user.update({
      where: { id },
      data: {
        passwordHash: await bcrypt.hash(input.new_password, 12),
        refreshTokenHash: null,
      },
    });
  }
}
