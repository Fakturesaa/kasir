import {
  ConflictException,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { UserRole } from '@prisma/client';
import * as bcrypt from 'bcryptjs';
import { PrismaService } from '../prisma/prisma.service';
import { LoginDto, RegisterDto } from './auth.dto';

@Injectable()
export class AuthService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly jwt: JwtService,
  ) {}

  async register(input: RegisterDto) {
    if (process.env.REGISTER_ENABLED !== 'true') {
      throw new UnauthorizedException('Pendaftaran kasir dinonaktifkan');
    }

    const passwordHash = await bcrypt.hash(input.password, 12);
    try {
      const user = await this.prisma.user.create({
        data: {
          username: input.username.trim(),
          fullName: input.full_name.trim(),
          passwordHash,
          role: UserRole.KASIR,
        },
        select: { id: true, username: true, fullName: true, role: true },
      });
      return { user };
    } catch (error) {
      if (this.isUniqueViolation(error)) {
        throw new ConflictException('Username sudah digunakan');
      }
      throw error;
    }
  }

  async login(input: LoginDto) {
    const user = await this.prisma.user.findFirst({
      where: {
        username: input.username.trim(),
        isActive: true,
        deletedAt: null,
      },
    });
    if (!user || !(await bcrypt.compare(input.password, user.passwordHash))) {
      throw new UnauthorizedException('Username atau password salah');
    }
    return this.issueTokens(user);
  }

  async refresh(refreshToken: string) {
    let payload: { sub: string; tokenUse: string };
    try {
      payload = await this.jwt.verifyAsync(refreshToken, {
        secret: process.env.JWT_REFRESH_SECRET,
      });
    } catch {
      throw new UnauthorizedException('Refresh token tidak valid atau kedaluwarsa');
    }
    if (payload.tokenUse !== 'refresh' || !payload.sub) {
      throw new UnauthorizedException('Refresh token tidak valid');
    }

    const user = await this.prisma.user.findFirst({
      where: { id: payload.sub, isActive: true, deletedAt: null },
    });
    if (
      !user?.refreshTokenHash ||
      !(await bcrypt.compare(refreshToken, user.refreshTokenHash))
    ) {
      throw new UnauthorizedException('Refresh token sudah tidak berlaku');
    }
    return this.issueTokens(user);
  }

  async logout(userId: string): Promise<void> {
    await this.prisma.user.update({
      where: { id: userId },
      data: { refreshTokenHash: null },
    });
  }

  private async issueTokens(user: {
    id: string;
    username: string;
    fullName: string;
    role: UserRole;
  }) {
    const accessToken = await this.jwt.signAsync(
      {
        id: user.id,
        username: user.username,
        role: user.role,
        tokenUse: 'access',
      },
      {
        secret: process.env.JWT_ACCESS_SECRET,
        expiresIn: this.durationInSeconds(process.env.JWT_ACCESS_TTL ?? '15m'),
      },
    );
    const refreshToken = await this.jwt.signAsync(
      { sub: user.id, tokenUse: 'refresh' },
      {
        secret: process.env.JWT_REFRESH_SECRET,
        expiresIn: this.durationInSeconds(process.env.JWT_REFRESH_TTL ?? '30d'),
      },
    );

    await this.prisma.user.update({
      where: { id: user.id },
      data: { refreshTokenHash: await bcrypt.hash(refreshToken, 12) },
    });
    return {
      user: {
        id: user.id,
        username: user.username,
        full_name: user.fullName,
        role: user.role,
      },
      access_token: accessToken,
      refresh_token: refreshToken,
    };
  }

  private isUniqueViolation(error: unknown): boolean {
    return (
      typeof error === 'object' &&
      error !== null &&
      'code' in error &&
      (error as { code?: string }).code === 'P2002'
    );
  }

  private durationInSeconds(value: string): number {
    const match = /^(\d+)(s|m|h|d)$/.exec(value);
    if (!match) {
      throw new Error('JWT TTL harus berupa durasi seperti 15m atau 30d');
    }
    const amount = Number(match[1]);
    const multiplier = { s: 1, m: 60, h: 3600, d: 86400 }[match[2] as 's' | 'm' | 'h' | 'd'];
    return amount * multiplier;
  }
}
