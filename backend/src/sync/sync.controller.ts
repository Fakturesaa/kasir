import { Body, Controller, Get, Post, Query, UseGuards } from '@nestjs/common';
import { AuthUser, CurrentUser, JwtAuthGuard } from '../common/auth';
import { SyncPushDto } from './sync.dto';
import { SyncService } from './sync.service';

@Controller('sync')
@UseGuards(JwtAuthGuard)
export class SyncController {
  constructor(private readonly sync: SyncService) {}

  @Post('push')
  push(@Body() body: SyncPushDto, @CurrentUser() user: AuthUser) {
    return this.sync.push(body, user);
  }

  @Get('pull')
  pull(@Query('since') since: string) {
    return this.sync.pull(since);
  }
}
