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

    const session = await this.prisma.adminSession.findUnique({
      where: { id: String(payload.sid) },
      include: {
        adminUser: {
          include: { role: true },
        },
      },
    });

    if (
      !session ||
      session.revokedAt !== null ||
      session.expiresAt.getTime() <= Date.now() ||
      session.adminUserId !== String(payload.sub)
    ) {
      throw new UnauthorizedException('Admin session revoked or expired.');
    }

    const admin = session.adminUser;
    if (!admin || !admin.isActive) {
      throw new ForbiddenException('Admin account is inactive or disabled.');
    }

    const canonicalRole = canonicalizeAdminRole(admin.role?.name);
    const isOwner = canonicalRole === 'Owner/Admin';

    request.adminUser = {
      sub: admin.id,
      sid: session.id,
      phone: admin.phone,
      email: admin.email,
      fullName: admin.fullName,
      role: canonicalRole,
      rawRole: admin.role?.name,
    };

    if (!requiredRoles || requiredRoles.length === 0 || isOwner) {
      return true;
    }

    const normalizedRequired = requiredRoles.map((r) => canonicalizeAdminRole(r));
    const hasRole =
      normalizedRequired.includes(canonicalRole) ||
      requiredRoles.includes(admin.role?.name);
    if (!hasRole) {
      throw new ForbiddenException(
        `Access forbidden. Required role(s): ${requiredRoles.join(', ')}`,
      );
    }

    return true;
  }
}
