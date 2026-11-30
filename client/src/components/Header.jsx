import React from 'react';
import { useAuth } from '../context/AuthContext';
import ThemeToggle from './ThemeToggle';
import { Avatar } from './ui';
import { ChevronRightIcon, MenuIcon } from './icons';

const roleLabels = {
  admin: 'Administrator',
  bus_operator: 'Bus operator',
  transport_authority: 'Transport authority',
};

const Header = ({ onMenu }) => {
  const { user } = useAuth();
  const roleLabel = roleLabels[user?.role] || 'Console';

  return (
    <header className="sticky top-0 z-30 border-b border-line bg-app/85 backdrop-blur-md">
      <div className="flex h-14 items-center gap-3 px-4 sm:px-6 lg:px-8">
        <button
          type="button"
          onClick={onMenu}
          className="flex h-8 w-8 items-center justify-center rounded-md text-muted transition-colors hover:bg-surface-2 hover:text-ink md:hidden"
          aria-label="Open navigation"
        >
          <MenuIcon className="h-4.5 w-4.5" />
        </button>

        <div className="hidden items-center gap-1.5 text-[13px] sm:flex">
          <span className="text-muted">DiDa Transit</span>
          <ChevronRightIcon className="h-3.5 w-3.5 text-faint" />
          <span className="font-medium text-ink">{roleLabel}</span>
        </div>

        <div className="ml-auto flex items-center gap-1">
          <ThemeToggle />
          <div className="mx-1.5 hidden h-5 w-px bg-line sm:block" />
          <div className="hidden text-right sm:block">
            <p className="text-[13px] font-medium leading-tight text-ink">{user?.fullName}</p>
            <p className="text-[11px] leading-tight text-muted">{user?.email}</p>
          </div>
          <Avatar name={user?.fullName} className="ml-1.5" />
        </div>
      </div>
    </header>
  );
};

export default Header;
