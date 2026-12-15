export const toggleSort = (sort, key) => {
  if (sort?.key === key) {
    return { key, direction: sort.direction === 'asc' ? 'desc' : 'asc' };
  }
  return { key, direction: 'asc' };
};

const normalize = (value) => {
  if (value === null || value === undefined || value === '') return null;
  if (value instanceof Date) return value.getTime();
  if (typeof value === 'number') return Number.isFinite(value) ? value : null;
  if (typeof value === 'boolean') return value ? 1 : 0;
  return String(value).toLowerCase();
};

export const sortRows = (rows, sort, accessors = {}) => {
  if (!sort?.key) return rows;

  const getValue = accessors[sort.key] || ((row) => row[sort.key]);
  const direction = sort.direction === 'desc' ? -1 : 1;

  return [...rows].sort((a, b) => {
    const aValue = normalize(getValue(a));
    const bValue = normalize(getValue(b));

    if (aValue === null && bValue === null) return 0;
    if (aValue === null) return 1;
    if (bValue === null) return -1;

    if (typeof aValue === 'number' && typeof bValue === 'number') {
      return (aValue - bValue) * direction;
    }

    return (
      String(aValue).localeCompare(String(bValue), undefined, {
        numeric: true,
        sensitivity: 'base',
      }) * direction
    );
  });
};
