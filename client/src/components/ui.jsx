import React, { useEffect } from 'react';
import {
  AlertIcon,
  ArrowDownIcon,
  ArrowUpIcon,
  CheckIcon,
  SearchIcon,
  SortIcon,
  XIcon,
} from './icons';

export const cn = (...classes) => classes.filter(Boolean).join(' ');

const buttonBase =
  'inline-flex items-center justify-center gap-2 rounded-md font-medium transition-colors focus:outline-none focus-visible:ring-2 focus-visible:ring-primary/30 disabled:pointer-events-none disabled:opacity-50';

const buttonVariants = {
  primary: 'bg-primary text-white shadow-sm hover:bg-primary-hover',
  secondary:
    'border border-line bg-surface text-ink shadow-sm hover:bg-surface-2 hover:text-ink',
  ghost: 'text-muted hover:bg-surface-2 hover:text-ink',
  danger:
    'border border-red-200 bg-red-50 text-red-700 hover:bg-red-100 dark:border-red-900/60 dark:bg-red-950/40 dark:text-red-300 dark:hover:bg-red-950/70',
  'danger-solid': 'bg-red-600 text-white shadow-sm hover:bg-red-700',
  link: 'text-primary underline-offset-4 hover:underline dark:text-accent',
};

const buttonSizes = {
  sm: 'h-8 px-2.5 text-xs',
  md: 'h-9 px-3.5 text-sm',
  lg: 'h-10 px-4 text-sm',
  icon: 'h-8 w-8',
};

export const buttonStyles = ({ variant = 'primary', size = 'md', className } = {}) =>
  cn(buttonBase, buttonVariants[variant], buttonSizes[size], className);

export const Button = ({
  variant = 'primary',
  size = 'md',
  className,
  type = 'button',
  ...props
}) => (
  <button type={type} className={buttonStyles({ variant, size, className })} {...props} />
);

export const inputClass =
  'h-9 w-full rounded-md border border-line bg-surface px-3 text-sm text-ink shadow-sm outline-none transition placeholder:text-faint focus:border-primary/60 focus:ring-2 focus:ring-primary/15 disabled:cursor-not-allowed disabled:bg-surface-2 disabled:text-muted';

export const Input = ({ className, ...props }) => (
  <input className={cn(inputClass, className)} {...props} />
);

export const Select = ({ className, children, ...props }) => (
  <select className={cn(inputClass, 'pr-8', className)} {...props}>
    {children}
  </select>
);

export const Textarea = ({ className, ...props }) => (
  <textarea
    className={cn(
      'w-full rounded-md border border-line bg-surface px-3 py-2 text-sm text-ink shadow-sm outline-none transition placeholder:text-faint focus:border-primary/60 focus:ring-2 focus:ring-primary/15',
      className
    )}
    {...props}
  />
);

export const Field = ({ label, hint, htmlFor, children, className }) => (
  <div className={className}>
    {label && (
      <label htmlFor={htmlFor} className="mb-1.5 block text-[13px] font-medium text-ink">
        {label}
      </label>
    )}
    {children}
    {hint && <p className="mt-1.5 text-xs text-muted">{hint}</p>}
  </div>
);

export const SearchInput = ({ className, ...props }) => (
  <div className={cn('relative', className)}>
    <SearchIcon className="pointer-events-none absolute left-2.5 top-1/2 h-4 w-4 -translate-y-1/2 text-faint" />
    <input className={cn(inputClass, 'pl-8')} type="search" {...props} />
  </div>
);

export const Card = ({ className, children, ...props }) => (
  <div
    className={cn('rounded-lg border border-line bg-surface shadow-sm', className)}
    {...props}
  >
    {children}
  </div>
);

export const CardHeader = ({ title, description, actions, className }) => (
  <div
    className={cn(
      'flex flex-wrap items-start justify-between gap-3 border-b border-line px-4 py-3.5 sm:px-5',
      className
    )}
  >
    <div className="min-w-0">
      <h3 className="text-sm font-semibold text-ink">{title}</h3>
      {description && <p className="mt-0.5 text-xs text-muted">{description}</p>}
    </div>
    {actions && <div className="flex flex-wrap items-center gap-2">{actions}</div>}
  </div>
);

export const PageHeader = ({ eyebrow, title, description, actions }) => (
  <div className="mb-6 flex flex-wrap items-end justify-between gap-4">
    <div className="min-w-0">
      {eyebrow && (
        <p className="text-[11px] font-semibold uppercase tracking-[0.16em] text-primary dark:text-accent">
          {eyebrow}
        </p>
      )}
      <h1 className="mt-1 text-xl font-semibold tracking-tight text-ink sm:text-2xl">
        {title}
      </h1>
      {description && (
        <p className="mt-1 max-w-2xl text-sm leading-relaxed text-muted">{description}</p>
      )}
    </div>
    {actions && <div className="flex flex-wrap items-center gap-2">{actions}</div>}
  </div>
);

export const StatCard = ({ label, value, hint, icon, className }) => (
  <Card className={cn('p-4', className)}>
    <div className="flex items-start justify-between gap-3">
      <div className="min-w-0">
        <p className="text-xs font-medium text-muted">{label}</p>
        <p className="mt-2 truncate text-2xl font-semibold tracking-tight text-ink">
          {value}
        </p>
        {hint && <p className="mt-1 text-xs text-faint">{hint}</p>}
      </div>
      {icon && (
        <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-md border border-line bg-surface-2 text-muted">
          {icon}
        </span>
      )}
    </div>
  </Card>
);

const badgeTones = {
  green:
    'border-emerald-200 bg-emerald-50 text-emerald-700 dark:border-emerald-900/60 dark:bg-emerald-950/40 dark:text-emerald-300',
  red:
    'border-red-200 bg-red-50 text-red-700 dark:border-red-900/60 dark:bg-red-950/40 dark:text-red-300',
  amber:
    'border-amber-200 bg-amber-50 text-amber-700 dark:border-amber-900/60 dark:bg-amber-950/40 dark:text-amber-300',
  blue:
    'border-sky-200 bg-sky-50 text-sky-700 dark:border-sky-900/60 dark:bg-sky-950/40 dark:text-sky-300',
  purple:
    'border-violet-200 bg-violet-50 text-violet-700 dark:border-violet-900/60 dark:bg-violet-950/40 dark:text-violet-300',
  neutral: 'border-line bg-surface-2 text-muted',
};

export const Badge = ({ tone = 'neutral', dot = false, children, className }) => (
  <span
    className={cn(
      'inline-flex items-center gap-1.5 rounded-full border px-2 py-0.5 text-[11px] font-medium',
      badgeTones[tone],
      className
    )}
  >
    {dot && <span className="h-1.5 w-1.5 rounded-full bg-current" />}
    {children}
  </span>
);

export const TableWrap = ({ className, children }) => (
  <div className={cn('overflow-x-auto', className)}>{children}</div>
);

export const Table = ({ className, children }) => (
  <table
    className={cn(
      'w-full border-collapse text-left text-sm [&_tbody_tr:last-child_td]:border-b-0',
      className
    )}
  >
    {children}
  </table>
);

export const Th = ({ className, children, ...props }) => (
  <th
    className={cn(
      'whitespace-nowrap border-b border-line bg-surface-2/70 px-4 py-2.5 text-[11px] font-semibold uppercase tracking-wider text-muted',
      className
    )}
    {...props}
  >
    {children}
  </th>
);

export const SortableTh = ({ sortKey, sort, onSort, align = 'left', className, children }) => {
  const active = sort?.key === sortKey;
  const Icon = active ? (sort.direction === 'desc' ? ArrowDownIcon : ArrowUpIcon) : SortIcon;

  return (
    <Th
      className={className}
      aria-sort={active ? (sort.direction === 'desc' ? 'descending' : 'ascending') : 'none'}
    >
      <button
        type="button"
        onClick={() => onSort(sortKey)}
        className={cn(
          'inline-flex items-center gap-1.5 whitespace-nowrap uppercase tracking-wider transition-colors hover:text-ink',
          align === 'right' && 'w-full justify-end',
          active && 'text-ink'
        )}
      >
        <span>{children}</span>
        <Icon
          className={cn(
            'h-3 w-3 shrink-0',
            active ? 'text-primary dark:text-accent' : 'text-faint'
          )}
        />
      </button>
    </Th>
  );
};

export const TableFilter = ({ label, value, onChange, options, className }) => (
  <select
    aria-label={label}
    value={value}
    onChange={onChange}
    className={cn(
      'h-8 w-auto rounded-md border border-line bg-surface px-2.5 pr-7 text-xs text-ink shadow-sm outline-none transition focus:border-primary/60 focus:ring-2 focus:ring-primary/15 disabled:cursor-not-allowed disabled:bg-surface-2 disabled:text-muted',
      className
    )}
  >
    {options.map((option) => (
      <option key={option.value} value={option.value}>
        {option.label}
      </option>
    ))}
  </select>
);

export const Td = ({ className, children, colSpan }) => (
  <td
    colSpan={colSpan}
    className={cn('border-b border-line/70 px-4 py-3 align-middle text-sm text-ink', className)}
  >
    {children}
  </td>
);

export const Tr = ({ className, children }) => (
  <tr className={cn('transition-colors hover:bg-surface-2/60', className)}>{children}</tr>
);

export const Avatar = ({ name = '', className }) => {
  const initials = name
    .split(' ')
    .filter(Boolean)
    .slice(0, 2)
    .map((part) => part[0]?.toUpperCase())
    .join('');

  return (
    <span
      className={cn(
        'flex h-8 w-8 shrink-0 items-center justify-center rounded-full border border-line bg-surface-2 text-[11px] font-semibold text-muted',
        className
      )}
      aria-hidden="true"
    >
      {initials || 'U'}
    </span>
  );
};

export const EmptyState = ({ icon, title, description, action }) => (
  <div className="flex flex-col items-center justify-center px-6 py-14 text-center">
    {icon && (
      <span className="mb-3 flex h-10 w-10 items-center justify-center rounded-full border border-line bg-surface-2 text-muted">
        {icon}
      </span>
    )}
    <p className="text-sm font-medium text-ink">{title}</p>
    {description && <p className="mt-1 max-w-sm text-xs text-muted">{description}</p>}
    {action && <div className="mt-4">{action}</div>}
  </div>
);

export const Spinner = ({ className }) => (
  <svg
    viewBox="0 0 24 24"
    fill="none"
    className={cn('h-4 w-4 animate-spin', className)}
    aria-hidden="true"
  >
    <circle cx="12" cy="12" r="9" stroke="currentColor" strokeWidth="2.5" opacity="0.2" />
    <path
      d="M21 12a9 9 0 0 0-9-9"
      stroke="currentColor"
      strokeWidth="2.5"
      strokeLinecap="round"
    />
  </svg>
);

export const LoadingState = ({ label = 'Loading...' }) => (
  <div className="flex items-center justify-center gap-2 py-20 text-sm text-muted">
    <Spinner />
    <span>{label}</span>
  </div>
);

export const Alert = ({ tone = 'error', children, className }) => {
  const tones = {
    error:
      'border-red-200 bg-red-50 text-red-700 dark:border-red-900/60 dark:bg-red-950/40 dark:text-red-300',
    success:
      'border-emerald-200 bg-emerald-50 text-emerald-700 dark:border-emerald-900/60 dark:bg-emerald-950/40 dark:text-emerald-300',
    info: 'border-sky-200 bg-sky-50 text-sky-700 dark:border-sky-900/60 dark:bg-sky-950/40 dark:text-sky-300',
  };

  return (
    <div
      className={cn(
        'flex items-start gap-2.5 rounded-md border px-3 py-2.5 text-sm',
        tones[tone],
        className
      )}
    >
      {tone === 'success' ? (
        <CheckIcon className="mt-0.5 h-4 w-4 shrink-0" />
      ) : (
        <AlertIcon className="mt-0.5 h-4 w-4 shrink-0" />
      )}
      <div className="min-w-0">{children}</div>
    </div>
  );
};

export const Toggle = ({ checked, onChange, label, description }) => (
  <div className="flex items-start justify-between gap-4">
    <div className="min-w-0">
      <p className="text-[13px] font-medium text-ink">{label}</p>
      {description && <p className="mt-0.5 text-xs text-muted">{description}</p>}
    </div>
    <button
      type="button"
      role="switch"
      aria-checked={checked}
      aria-label={label}
      onClick={() => onChange(!checked)}
      className={cn(
        'relative mt-0.5 inline-flex h-5 w-9 shrink-0 items-center rounded-full border transition-colors focus:outline-none focus-visible:ring-2 focus-visible:ring-primary/30',
        checked ? 'border-primary bg-primary' : 'border-line-strong bg-surface-3'
      )}
    >
      <span
        className={cn(
          'h-3.5 w-3.5 rounded-full bg-white shadow transition-transform',
          checked ? 'translate-x-[18px]' : 'translate-x-[3px]'
        )}
      />
    </button>
  </div>
);

export const Modal = ({ open, onClose, title, description, children, footer }) => {
  useEffect(() => {
    if (!open) return undefined;

    const handleKeyDown = (event) => {
      if (event.key === 'Escape') onClose();
    };

    document.addEventListener('keydown', handleKeyDown);
    return () => document.removeEventListener('keydown', handleKeyDown);
  }, [open, onClose]);

  if (!open) return null;

  return (
    <div
      className="fixed inset-0 z-50 flex items-end justify-center bg-black/50 p-4 backdrop-blur-sm sm:items-center"
      onMouseDown={(event) => {
        if (event.target === event.currentTarget) onClose();
      }}
    >
      <div
        role="dialog"
        aria-modal="true"
        aria-label={title}
        className="w-full max-w-lg overflow-hidden rounded-xl border border-line bg-surface shadow-2xl"
      >
        <div className="flex items-start justify-between gap-4 border-b border-line px-5 py-4">
          <div>
            <h3 className="text-base font-semibold text-ink">{title}</h3>
            {description && <p className="mt-0.5 text-xs text-muted">{description}</p>}
          </div>
          <button
            type="button"
            onClick={onClose}
            className="rounded-md p-1 text-muted transition-colors hover:bg-surface-2 hover:text-ink"
            aria-label="Close dialog"
          >
            <XIcon className="h-4 w-4" />
          </button>
        </div>
        <div className="max-h-[70vh] overflow-y-auto px-5 py-4">{children}</div>
        {footer && (
          <div className="flex items-center justify-end gap-2 border-t border-line bg-surface-2/50 px-5 py-3">
            {footer}
          </div>
        )}
      </div>
    </div>
  );
};
