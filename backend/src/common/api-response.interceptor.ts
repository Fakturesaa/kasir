import {
  CallHandler,
  ExecutionContext,
  Injectable,
  NestInterceptor,
} from '@nestjs/common';
import { map, Observable } from 'rxjs';

@Injectable()
export class ApiResponseInterceptor implements NestInterceptor {
  intercept(_context: ExecutionContext, next: CallHandler): Observable<unknown> {
    return next.handle().pipe(
      map((result) => {
        const response = _context.switchToHttp().getResponse<{ headersSent?: boolean }>();
        if (response.headersSent) return result;
        if (result && typeof result === 'object' && 'success' in result) {
          return result;
        }

        const value = result as
          | { data?: unknown; message?: string; meta?: unknown }
          | undefined;
        return {
          success: true,
          message: value?.message ?? 'OK',
          data: value && 'data' in value ? value.data : result ?? null,
          meta: value?.meta ?? {},
        };
      }),
    );
  }
}
