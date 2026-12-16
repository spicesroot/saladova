import { BadRequestException } from '@nestjs/common';

export type CanonicalUnit = 'g' | 'kg' | 'ml' | 'L' | 'pcs';
export type CanonicalBaseUnit = 'g' | 'ml' | 'pcs';
export type UnitDimension = 'WEIGHT' | 'VOLUME' | 'COUNT';

interface UnitSpec {
  canonical: CanonicalUnit;
  baseUnit: CanonicalBaseUnit;
  dimension: UnitDimension;
  factorToBase: number;
}

const UNIT_SPECS: Record<string, UnitSpec> = {
  // Weight -> base: g
  g: { canonical: 'g', baseUnit: 'g', dimension: 'WEIGHT', factorToBase: 1 },
  gm: { canonical: 'g', baseUnit: 'g', dimension: 'WEIGHT', factorToBase: 1 },
  gms: { canonical: 'g', baseUnit: 'g', dimension: 'WEIGHT', factorToBase: 1 },
  gram: { canonical: 'g', baseUnit: 'g', dimension: 'WEIGHT', factorToBase: 1 },
  grams: { canonical: 'g', baseUnit: 'g', dimension: 'WEIGHT', factorToBase: 1 },
  kg: { canonical: 'kg', baseUnit: 'g', dimension: 'WEIGHT', factorToBase: 1000 },
  kgs: { canonical: 'kg', baseUnit: 'g', dimension: 'WEIGHT', factorToBase: 1000 },
  kilogram: { canonical: 'kg', baseUnit: 'g', dimension: 'WEIGHT', factorToBase: 1000 },
  kilograms: { canonical: 'kg', baseUnit: 'g', dimension: 'WEIGHT', factorToBase: 1000 },

  // Volume -> base: ml
  ml: { canonical: 'ml', baseUnit: 'ml', dimension: 'VOLUME', factorToBase: 1 },
  milliliter: { canonical: 'ml', baseUnit: 'ml', dimension: 'VOLUME', factorToBase: 1 },
  milliliters: { canonical: 'ml', baseUnit: 'ml', dimension: 'VOLUME', factorToBase: 1 },
  millilitre: { canonical: 'ml', baseUnit: 'ml', dimension: 'VOLUME', factorToBase: 1 },
  millilitres: { canonical: 'ml', baseUnit: 'ml', dimension: 'VOLUME', factorToBase: 1 },
  l: { canonical: 'L', baseUnit: 'ml', dimension: 'VOLUME', factorToBase: 1000 },
  lt: { canonical: 'L', baseUnit: 'ml', dimension: 'VOLUME', factorToBase: 1000 },
  ltr: { canonical: 'L', baseUnit: 'ml', dimension: 'VOLUME', factorToBase: 1000 },
  liter: { canonical: 'L', baseUnit: 'ml', dimension: 'VOLUME', factorToBase: 1000 },
  liters: { canonical: 'L', baseUnit: 'ml', dimension: 'VOLUME', factorToBase: 1000 },
  litre: { canonical: 'L', baseUnit: 'ml', dimension: 'VOLUME', factorToBase: 1000 },
  litres: { canonical: 'L', baseUnit: 'ml', dimension: 'VOLUME', factorToBase: 1000 },

  // Count -> base: pcs
  pcs: { canonical: 'pcs', baseUnit: 'pcs', dimension: 'COUNT', factorToBase: 1 },
  pc: { canonical: 'pcs', baseUnit: 'pcs', dimension: 'COUNT', factorToBase: 1 },
  piece: { canonical: 'pcs', baseUnit: 'pcs', dimension: 'COUNT', factorToBase: 1 },
  pieces: { canonical: 'pcs', baseUnit: 'pcs', dimension: 'COUNT', factorToBase: 1 },
  unit: { canonical: 'pcs', baseUnit: 'pcs', dimension: 'COUNT', factorToBase: 1 },
  units: { canonical: 'pcs', baseUnit: 'pcs', dimension: 'COUNT', factorToBase: 1 },
  each: { canonical: 'pcs', baseUnit: 'pcs', dimension: 'COUNT', factorToBase: 1 },
  nos: { canonical: 'pcs', baseUnit: 'pcs', dimension: 'COUNT', factorToBase: 1 },
};

export function getUnitSpec(rawUnit: string): UnitSpec {
  const key = (rawUnit ?? '').trim().toLowerCase();
  const spec = UNIT_SPECS[key];
  if (!spec) {
    throw new BadRequestException(
      `Unsupported unit of measure "${rawUnit}". Allowed canonical units: g, kg, ml, L, pcs.`,
    );
  }
  return spec;
}

export function normalizeUnit(rawUnit: string): CanonicalUnit {
  return getUnitSpec(rawUnit).canonical;
}

export function areUnitsCompatible(fromUnit: string, toUnit: string): boolean {
  try {
    const fromSpec = getUnitSpec(fromUnit);
    const toSpec = getUnitSpec(toUnit);
    return fromSpec.dimension === toSpec.dimension;
  } catch {
    return false;
  }
}

export function assertUnitsCompatible(fromUnit: string, toUnit: string, context?: string): void {
  const fromSpec = getUnitSpec(fromUnit);
  const toSpec = getUnitSpec(toUnit);
  if (fromSpec.dimension !== toSpec.dimension) {
    const prefix = context ? `${context}: ` : '';
    throw new BadRequestException(
      `${prefix}Incompatible units "${fromUnit}" (${fromSpec.dimension}) and "${toUnit}" (${toSpec.dimension}).`,
    );
  }
}

export function convertQuantity(quantity: number, fromUnit: string, toUnit: string): number {
  if (!Number.isFinite(quantity)) {
    throw new BadRequestException('Quantity must be a finite number.');
  }
  const fromSpec = getUnitSpec(fromUnit);
  const toSpec = getUnitSpec(toUnit);
  if (fromSpec.dimension !== toSpec.dimension) {
    throw new BadRequestException(
      `Incompatible units: cannot convert from "${fromUnit}" (${fromSpec.dimension}) to "${toUnit}" (${toSpec.dimension}).`,
    );
  }
  if (fromSpec.canonical === toSpec.canonical) {
    return roundQuantity(quantity);
  }
  const inBase = quantity * fromSpec.factorToBase;
  return roundQuantity(inBase / toSpec.factorToBase);
}

export function toCanonicalBase(
  quantity: number,
  unit: string,
): { quantity: number; unit: CanonicalBaseUnit } {
  const spec = getUnitSpec(unit);
  return {
    quantity: roundQuantity(quantity * spec.factorToBase),
    unit: spec.baseUnit,
  };
}

export function getCompatibleUnits(unit: string): CanonicalUnit[] {
  const spec = getUnitSpec(unit);
  switch (spec.dimension) {
    case 'WEIGHT':
      return ['g', 'kg'];
    case 'VOLUME':
      return ['ml', 'L'];
    case 'COUNT':
      return ['pcs'];
  }
}

function roundQuantity(value: number): number {
  return Math.round(value * 10000) / 10000;
}
