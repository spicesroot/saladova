import { BadRequestException } from '@nestjs/common';

export type SelectionType =
  | 'SINGLE_OPTION'
  | 'SINGLE_SELECT_WITH_DEFAULT'
  | 'SINGLE_SELECT_NO_DEFAULT'
  | 'SINGLE_SELECT_OPTIONAL'
  | 'MULTI_SELECT'
  | 'MULTI_SELECT_WITH_DEFAULTS';

export type PricingMode = 'REPLACE_BASE' | 'ADD_ON';

export interface ProductConfigOptionRecord {
  id: string;
  name: string;
  value: string;
  price: number;
  isAvailable: boolean;
  isDefault: boolean;
  displayOrder: number;
}

export interface ProductOptionGroupRecord {
  id: string;
  name: string;
  selectionType: SelectionType;
  pricingMode: PricingMode;
  isRequired: boolean;
  minSelections: number;
  maxSelections?: number | null;
  displayOrder: number;
  options: ProductConfigOptionRecord[];
}

const SINGLE_SELECT_TYPES = new Set<SelectionType>([
  'SINGLE_OPTION',
  'SINGLE_SELECT_WITH_DEFAULT',
  'SINGLE_SELECT_NO_DEFAULT',
  'SINGLE_SELECT_OPTIONAL',
]);

export function parseConfigurationFromMetadata(
  meta: unknown,
): ProductOptionGroupRecord[] {
  if (!meta || typeof meta !== 'object' || Array.isArray(meta)) return [];
  const rec = meta as Record<string, unknown>;

  if (Array.isArray(rec.configurationGroups) && rec.configurationGroups.length > 0) {
    return rec.configurationGroups
      .filter((g): g is Record<string, unknown> => !!g && typeof g === 'object')
      .map((g, gIdx) => {
        const selType = String(
          g.selectionType ?? 'SINGLE_SELECT_NO_DEFAULT',
        ).toUpperCase() as SelectionType;
        const isSingle = SINGLE_SELECT_TYPES.has(selType);
        const isRequired =
          typeof g.isRequired === 'boolean'
            ? g.isRequired
            : selType === 'SINGLE_OPTION' ||
              selType === 'SINGLE_SELECT_WITH_DEFAULT' ||
              selType === 'SINGLE_SELECT_NO_DEFAULT';

        const rawOpts = Array.isArray(g.options) ? g.options : [];
        const options: ProductConfigOptionRecord[] = rawOpts
          .filter((o): o is Record<string, unknown> => !!o && typeof o === 'object')
          .map((o, oIdx) => ({
            id: String(o.id ?? `opt-${oIdx}`).trim(),
            name: String(o.name ?? o.label ?? '').trim(),
            value: String(o.value ?? o.name ?? o.label ?? '').trim(),
            price: Number(o.price ?? 0) || 0,
            isAvailable: o.isAvailable !== false,
            isDefault: o.isDefault === true,
            displayOrder: Number(o.displayOrder ?? oIdx) || oIdx,
          }));

        return {
          id: String(g.id ?? `group-${gIdx}`).trim(),
          name: String(g.name ?? 'Options').trim(),
          selectionType: selType,
          pricingMode:
            String(g.pricingMode ?? 'ADD_ON').toUpperCase() === 'REPLACE_BASE'
              ? 'REPLACE_BASE'
              : 'ADD_ON',
          isRequired,
          minSelections:
            g.minSelections !== undefined
              ? Number(g.minSelections)
              : isRequired && isSingle
                ? 1
                : 0,
          maxSelections:
            g.maxSelections !== undefined && g.maxSelections !== null
              ? Number(g.maxSelections)
              : isSingle
                ? 1
                : null,
          displayOrder: Number(g.displayOrder ?? gIdx) || gIdx,
          options,
        };
      });
  }

  // Legacy packSizes fallback
  if (Array.isArray(rec.packSizes) && rec.packSizes.length > 0) {
    const options: ProductConfigOptionRecord[] = rec.packSizes
      .filter((p): p is Record<string, unknown> => !!p && typeof p === 'object')
      .map((p, idx) => ({
        id: String(p.id ?? `pack-${idx}`).trim(),
        name: String(p.label ?? '').trim(),
        value: `${p.quantityValue ?? ''} ${p.unit ?? ''}`.trim(),
        price: Number(p.price ?? 0) || 0,
        isAvailable: p.isAvailable !== false,
        isDefault: p.isDefault === true,
        displayOrder: idx,
      }));
    if (options.length > 0) {
      const availCount = options.filter((o) => o.isAvailable).length;
      const defCount = options.filter((o) => o.isAvailable && o.isDefault).length;
      const selectionType: SelectionType =
        availCount === 1
          ? 'SINGLE_OPTION'
          : defCount === 1
            ? 'SINGLE_SELECT_WITH_DEFAULT'
            : 'SINGLE_SELECT_NO_DEFAULT';
      return [
        {
          id: 'pack_size',
          name: 'Pack Size',
          selectionType,
          pricingMode: 'REPLACE_BASE',
          isRequired: true,
          minSelections: 1,
          maxSelections: 1,
          displayOrder: 0,
          options,
        },
      ];
    }
  }

  return [];
}

export function validateAdminConfigurationGroups(meta: unknown): void {
  if (!meta || typeof meta !== 'object' || Array.isArray(meta)) return;
  const rec = meta as Record<string, unknown>;
  if (!Array.isArray(rec.configurationGroups)) return;

  const groups = parseConfigurationFromMetadata(meta);
  for (const g of groups) {
    if (!g.name) {
      throw new BadRequestException(
        `Configuration group "${g.id}" must have a name.`,
      );
    }
    const defaults = g.options.filter((o) => o.isDefault);
    if (SINGLE_SELECT_TYPES.has(g.selectionType) && defaults.length > 1) {
      throw new BadRequestException(
        `Single-select group "${g.name}" cannot have multiple default options.`,
      );
    }
    if (g.selectionType === 'SINGLE_SELECT_WITH_DEFAULT' && defaults.length === 0) {
      throw new BadRequestException(
        `Group "${g.name}" uses SINGLE_SELECT_WITH_DEFAULT and requires one default option.`,
      );
    }
    if (
      g.maxSelections !== undefined &&
      g.maxSelections !== null &&
      g.minSelections > g.maxSelections
    ) {
      throw new BadRequestException(
        `Group "${g.name}" cannot have minSelections greater than maxSelections.`,
      );
    }
    const availableCount = g.options.filter((o) => o.isAvailable).length;
    if (g.isRequired && g.minSelections > availableCount) {
      throw new BadRequestException(
        `Group "${g.name}" requires ${g.minSelections} selection(s) but only ${availableCount} available option(s) exist.`,
      );
    }
  }
}

export function validateAndPriceOrderConfiguration(
  basePrice: number,
  meta: unknown,
  rawCustomConfig: unknown,
): { unitPrice: number; snapshot: Record<string, unknown> | null } {
  const groups = parseConfigurationFromMetadata(meta);
  const cfg =
    rawCustomConfig && typeof rawCustomConfig === 'object'
      ? (rawCustomConfig as Record<string, unknown>)
      : null;

  // Extract client selection map from { selections: { groupId: [optId] } } or { selectedGroups: [...] }
  const selectionMap = new Map<string, string[]>();
  if (cfg?.selections && typeof cfg.selections === 'object' && !Array.isArray(cfg.selections)) {
    for (const [gid, val] of Object.entries(cfg.selections as Record<string, unknown>)) {
      if (Array.isArray(val)) {
        selectionMap.set(
          gid,
          val.map((v) => String(v)),
        );
      }
    }
  } else if (Array.isArray(cfg?.selectedGroups)) {
    for (const sg of cfg.selectedGroups) {
      if (sg && typeof sg === 'object') {
        const gObj = sg as Record<string, unknown>;
        const gid = String(gObj.groupId ?? '');
        const opts = Array.isArray(gObj.selectedOptions) ? gObj.selectedOptions : [];
        if (gid) {
          selectionMap.set(
            gid,
            opts
              .map((o) => (o && typeof o === 'object' ? String((o as Record<string, unknown>).id ?? '') : ''))
              .filter(Boolean),
          );
        }
      }
    }
  }

  // If no groups are configured, preserve standard basePrice
  if (groups.length === 0) {
    return {
      unitPrice: basePrice,
      snapshot: cfg,
    };
  }

  // If legacy client did not send selections for an optional-only product, still validate required groups
  let effectiveBase = basePrice;
  let addOnTotal = 0;
  const selectedGroupsSnapshot: Array<Record<string, unknown>> = [];

  for (const group of groups) {
    const selectedIds = selectionMap.get(group.id) ?? [];
    const effectiveMin = group.isRequired
      ? Math.max(1, group.minSelections)
      : group.minSelections;

    if (selectedIds.length < effectiveMin) {
      throw new BadRequestException(
        `Missing required selection for "${group.name}".`,
      );
    }
    if (
      group.maxSelections !== undefined &&
      group.maxSelections !== null &&
      selectedIds.length > group.maxSelections
    ) {
      throw new BadRequestException(
        `Too many selections for "${group.name}" (max ${group.maxSelections}).`,
      );
    }

    const selectedOpts: Array<Record<string, unknown>> = [];
    for (const sid of selectedIds) {
      const opt = group.options.find((o) => o.id === sid);
      if (!opt || !opt.isAvailable) {
        throw new BadRequestException(
          `Selected option "${sid}" in "${group.name}" is unavailable or invalid.`,
        );
      }
      if (group.pricingMode === 'REPLACE_BASE') {
        effectiveBase = opt.price;
      } else {
        addOnTotal += opt.price;
      }
      selectedOpts.push({
        id: opt.id,
        name: opt.name,
        value: opt.value,
        price: opt.price,
      });
    }

    if (selectedOpts.length > 0) {
      selectedGroupsSnapshot.push({
        groupId: group.id,
        groupName: group.name,
        selectionType: group.selectionType,
        pricingMode: group.pricingMode,
        selectedOptions: selectedOpts,
      });
    }
  }

  const unitPrice = parseFloat((effectiveBase + addOnTotal).toFixed(2));
  return {
    unitPrice,
    snapshot:
      selectedGroupsSnapshot.length > 0
        ? {
            ...(cfg ?? {}),
            type: 'CONFIGURED_PRODUCT',
            unitPrice,
            selectedGroups: selectedGroupsSnapshot,
          }
        : cfg,
  };
}
