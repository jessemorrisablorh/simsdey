/**
 * Utility formatters matching lib/core/utils/formatters.dart exactly
 */

/**
 * Formats MB or GB data sizes e.g. "100 MB", "500 MB", "1 GB", "1.5 GB", "5 GB"
 * Matches lib/core/utils/formatters.dart -> formatDataAllowance(int megabytes)
 */
export function formatDataAllowance(megabytes) {
  const mb = Number(megabytes) || 0;
  if (mb >= 1024) {
    const gb = mb / 1024;
    return `${Number.isInteger(gb) ? gb : gb.toFixed(1)} GB`;
  }
  return `${mb} MB`;
}

/**
 * Formats amount into Ghanaian Cedis (GH₵)
 */
export function formatGhs(amount) {
  return `GH₵ ${Number(amount || 0).toFixed(2)}`;
}

/**
 * Formats base USD price
 */
export function formatUsd(amount) {
  return `$${Number(amount || 0).toFixed(2)}`;
}
