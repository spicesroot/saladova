import {
  Injectable,
  CanActivate,
  ExecutionContext,
  UnauthorizedException,
  ForbiddenException,
  SetMetadata,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { JwtService } from '@nestjs/jwt';
import { PrismaService } from '../../modules/prisma/prisma.service';

export const ROLES_KEY = 'roles';
export const Roles = (...roles: string[]) => SetMetadata(ROLES_KEY, roles);

const OWNER_ROLE_NAMES = new Set(['Owner/Admin', 'Super Admin']);

export function canonicalizeAdminRole(roleName?: string | null): string {
  const trimmed = (roleName || '').trim();
  if (OWNER_ROLE_NAMES.has(trimmed)) {
    return 'Owner/Admin';
  }
  return trimmed;
}

@Injectable()
export class AdminRbacGuard implements CanActivate {
  private static readonly SESSION_CACHE_TTL_MS = 15_000;
  private static readonly MAX_CACHE_ENTRIES = 200;
  private static readonly sessionCache = new Map<
    string,
    {
      expiresAtMs: number;
      cachedUntilMs: number;
      adminUserId: string;
      admin: {
        id: string;
        phone: string;
        email: string | null;
        fullName: string;
        isActive: boolean;
        roleName: string | null;
      };
    }
  >();

  public static invalidateSession(sid: string) {
    AdminRbacGuard.sessionCache.delete(String(sid));
  }

  constructor(
    private readonly reflector: Reflector,
    private readonly jwtService: JwtService,
    private readonly prisma: PrismaService,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const requiredRoles = this.reflector.getAllAndOverride<string[]>(ROLES_KEY, [
      context.getHandler(),
      context.getClass(),
    ]);

    const request = context.switchToHttp().getRequest();
    const authHeader = request.headers['authorization'];

    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      throw new UnauthorizedException('Administrative authorization token required.');
    }

    const token = authHeader.split(' ')[1];
    let payload: any;
    try {
      payload = this.jwtService.verify(token, {
        secret: process.env.JWT_ACCESS_SECRET || 'saladova-access-secret-2026',
      });
    } catch {
      throw new UnauthorizedException('Admin session invalid or expired.');
    }

    if (payload.type !== 'admin_access' || !payload.sid || !payload.sub) {
      throw new ForbiddenException('Admin access privileges required.');
    }

    const sid = String(payload.sid);
    const sub = String(payload.sub);
    const now = Date.now();
    const cached = AdminRbacGuard.sessionCache.get(sid);

    let adminData: {
      id: string;
      phone: string;
      email: string | null;
      fullName: string;
      isActive: boolean;
      roleName: string | null;
    };

    if (
      cached &&
      cached.cachedUntilMs > now &&
      cached.expiresAtMs > now &&
      cached.adminUserId === sub
    ) {
      adminData = cached.admin;
    } else {
      const session = await this.prisma.adminSession.findUnique({
        where: { id: sid },
        select: {
          revokedAt: true,
          expiresAt: true,
          adminUserId: true,
          adminUser: {
            select: {
              id: true,
              phone: true,
              email: true,
              fullName: true,
              isActive: true,
              role: { select: { name: true } },
            },
          },
        },
      });

      if (
        !session ||
        session.revokedAt !== null ||
        session.expiresAt.getTime() <= now ||
        session.adminUserId !== sub
      ) {
        AdminRbacGuard.sessionCache.delete(sid);
        throw new UnauthorizedException('Admin session revoked or expired.');
      }

      const admin = session.adminUser;
      adminData = {
        id: admin.id,
        phone: admin.phone,
        email: admin.email,
        fullName: admin.fullName,
        isActive: admin.isActive,
        roleName: admin.role?.name ?? null,
      };

      if (AdminRbacGuard.sessionCache.size >= AdminRbacGuard.MAX_CACHE_ENTRIES) {
        AdminRbacGuard.sessionCache.clear();
      }
      AdminRbacGuard.sessionCache.set(sid, {
        expiresAtMs: session.expiresAt.getTime(),
        cachedUntilMs: now + AdminRbacGuard.SESSION_CACHE_TTL_MS,
        adminUserId: session.adminUserId,
        admin: adminData,
      });
    }

    if (!adminData || !adminData.isActive) {
      throw new ForbiddenException('Admin account is inactive or disabled.');
    }

    const canonicalRole = canonicalizeAdminRole(adminData.roleName);
    const isOwner = canonicalRole === 'Owner/Admin';

    request.adminUser = {
      sub: adminData.id,
      sid,
      phone: adminData.phone,
      email: adminData.email,
      fullName: adminData.fullName,
      role: canonicalRole,
      rawRole: adminData.roleName,
    };

    if (!requiredRoles || requiredRoles.length === 0 || isOwner) {
      return true;
    }

    const normalizedRequired = requiredRoles.map((r) => canonicalizeAdminRole(r));
    const hasRole =
      normalizedRequired.includes(canonicalRole) ||
      (adminData.roleName !== null && requiredRoles.includes(adminData.roleName));
    if (!hasRole) {
      throw new ForbiddenException(
        `Access forbidden. Required role(s): ${requiredRoles.join(', ')}`,
      );
    }

    return true;
  }
}
