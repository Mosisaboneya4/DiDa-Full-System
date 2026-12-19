import React from 'react';
import { Link, useLocation } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';
import { cn } from './ui';
import {
  BusIcon,
  ChartIcon,
  DashboardIcon,
  DatabaseIcon,
  IdCardIcon,
  LogOutIcon,
  MessageIcon,
  RouteIcon,
  SettingsIcon,
  ShieldIcon,
  TicketIcon,
  TrendingIcon,
  UserIcon,
  UsersIcon,
  NfcIcon,
  XIcon,
} from './icons';

const navigation = {
  admin: [
    {
      title: 'Overview',
      links: [{ path: '/admin', label: 'Dashboard', icon: DashboardIcon }],
    },
    {
      title: 'Administration',
      links: [
        { path: '/admin/users', label: 'Users', icon: UsersIcon },
        { path: '/admin/nfc-cards', label: 'NFC cards', icon: NfcIcon },
        { path: '/admin/config', label: 'Configuration', icon: SettingsIcon },
        { path: '/admin/backups', label: 'Backup data', icon: DatabaseIcon },
        { path: '/admin/profile', label: 'Profile', icon: UserIcon },
      ],
    },
  ],
  bus_operator: [
    {
      title: 'Overview',
      links: [{ path: '/operator', label: 'Dashboard', icon: DashboardIcon }],
    },
    {
      title: 'Fleet',
      links: [
        { path: '/operator/buses', label: 'Buses', icon: BusIcon },
        { path: '/operator/drivers', label: 'Drivers', icon: IdCardIcon },
        { path: '/operator/performance', label: 'Driver performance', icon: TrendingIcon },
        { path: '/operator/assign-driver', label: 'Assign driver', icon: RouteIcon },
      ],
    },
    {
      title: 'Operations',
      links: [
        { path: '/operator/revenue', label: 'Revenue', icon: ChartIcon },
        { path: '/operator/complaints', label: 'Complaints', icon: MessageIcon },
      ],
    },
    {
      title: 'Account',
      links: [{ path: '/operator/profile', label: 'Profile', icon: UserIcon }],
    },
  ],
  transport_authority: [
    {
      title: 'Overview',
      links: [{ path: '/authority', label: 'Dashboard', icon: DashboardIcon }],
    },
    {
      title: 'Network',
      links: [
        { path: '/authority/routes', label: 'Routes', icon: RouteIcon },
        { path: '/authority/fares', label: 'Fares', icon: TicketIcon },
        { path: '/authority/buses', label: 'Buses', icon: BusIcon },
      ],
    },
    {
      title: 'Oversight',
      links: [{ path: '/authority/reports', label: 'Audit reports', icon: ShieldIcon }],
    },
    {
      title: 'Account',
      links: [{ path: '/authority/profile', label: 'Profile', icon: UserIcon }],
    },
  ],
};

const roleLabels = {
  admin: 'Administrator',
  bus_operator: 'Bus operator',
  transport_authority: 'Transport authority',
};

const Sidebar = ({ open = false, onClose }) => {
  const { user, logout } = useAuth();
  const location = useLocation();
  const sections = navigation[user?.role] || navigation.admin;
  const roleLabel = roleLabels[user?.role] || 'Console';

  return (
    <aside
      className={cn(
        'fixed inset-y-0 left-0 z-40 flex w-64 flex-col border-r border-line bg-surface text-muted transition-transform duration-200 ease-out dark:border-white/[0.07] dark:bg-[#0d1015] dark:text-[#aeb4bd] md:translate-x-0',
        open ? 'translate-x-0' : '-translate-x-full'
      )}
    >
      <div className="flex h-14 items-center gap-2.5 border-b border-line px-4 dark:border-white/[0.07]">
        <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-lg bg-primary text-white dark:bg-[#3ecf8e] dark:text-[#08281b]">
          <BusIcon className="h-4 w-4" strokeWidth={2} />
        </span>
        <div className="min-w-0 flex-1">
          <p className="truncate text-sm font-semibold tracking-tight text-ink dark:text-white">
            DiDa Transit
          </p>
          <p className="truncate text-[11px] text-muted dark:text-[#7f8792]">{roleLabel} console</p>
        </div>
        <button
          type="button"
          onClick={onClose}
          className="rounded-md p-1 text-muted transition-colors hover:bg-surface-2 hover:text-ink dark:text-[#7f8792] dark:hover:bg-white/5 dark:hover:text-white md:hidden"
          aria-label="Close navigation"
        >
          <XIcon className="h-4 w-4" />
        </button>
      </div>

      <nav className="flex-1 overflow-y-auto px-3 py-4">
        {sections.map((section) => (
          <div key={section.title} className="mb-5 last:mb-0">
            <p className="px-2 pb-1.5 text-[10px] font-semibold uppercase tracking-[0.16em] text-faint dark:text-[#6b727d]">
              {section.title}
            </p>
            <ul className="space-y-0.5">
              {section.links.map((link) => {
                const active = location.pathname === link.path;
                const LinkIcon = link.icon;

                return (
                  <li key={link.path}>
                    <Link
                      to={link.path}
                      onClick={onClose}
                      className={cn(
                        'group relative flex items-center gap-2.5 rounded-md px-2 py-1.5 text-[13px] transition-colors',
                        active
                          ? 'bg-surface-2 text-ink dark:bg-white/[0.07] dark:text-white'
                          : 'text-muted hover:bg-surface-2 hover:text-ink dark:text-[#aeb4bd] dark:hover:bg-white/[0.04] dark:hover:text-white'
                      )}
                    >
                      {active && (
                        <span className="absolute inset-y-1.5 left-0 w-0.5 rounded-full bg-primary dark:bg-[#3ecf8e]" />
                      )}
                      <LinkIcon
                        className={cn(
                          'h-4 w-4 shrink-0 transition-colors',
                          active
                            ? 'text-primary dark:text-[#3ecf8e]'
                            : 'text-faint group-hover:text-muted dark:text-[#7f8792] dark:group-hover:text-[#aeb4bd]'
                        )}
                      />
                      <span className="truncate">{link.label}</span>
                    </Link>
                  </li>
                );
              })}
            </ul>
          </div>
        ))}
      </nav>

      <div className="border-t border-line p-3 dark:border-white/[0.07]">
        <div className="flex items-center gap-2.5 rounded-md px-2 py-2">
          <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-surface-2 text-[11px] font-semibold text-primary ring-1 ring-line dark:bg-[#1b2028] dark:text-[#3ecf8e] dark:ring-white/10">
            {(user?.fullName || 'U')
              .split(' ')
              .filter(Boolean)
              .slice(0, 2)
              .map((part) => part[0]?.toUpperCase())
              .join('')}
          </span>
          <div className="min-w-0 flex-1">
            <p className="truncate text-[13px] font-medium text-ink dark:text-white">
              {user?.fullName}
            </p>
            <p className="truncate text-[11px] text-muted dark:text-[#7f8792]">{user?.email}</p>
          </div>
          <button
            type="button"
            onClick={logout}
            title="Log out"
            aria-label="Log out"
            className="rounded-md p-1.5 text-muted transition-colors hover:bg-surface-2 hover:text-ink dark:text-[#7f8792] dark:hover:bg-white/5 dark:hover:text-white"
          >
            <LogOutIcon className="h-4 w-4" />
          </button>
        </div>
      </div>
    </aside>
  );
};

export default Sidebar;
