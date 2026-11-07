export function formatCountUpNumber(
  val: number,
  decimals: number = 0,
  prefix: string = '',
  suffix: string = ''
): string {
  const parts = val.toFixed(decimals).split('.');
  parts[0] = parts[0].replace(/\B(?=(\d{3})+(?!\d))/g, ',');
  const formatted = parts.join('.');
  return `${prefix}${formatted}${suffix}`;
}
