import React, { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import DashboardLayout from '../../components/DashboardLayout';
import { getDashboardStats } from '../../api/admin';
import { useAuth } from '../../context/AuthContext';
import {
  Avatar,
  Badge,
  Card,
  CardHeader,
  LoadingState,
  StatCard,
} from '../../components/ui';
import {
  ArrowRightIcon,
  BusIcon,
  ChevronRightIcon,
  IdCardIcon,
  RouteIcon,
  SettingsIcon,
  UserIcon,
  UsersIcon,
} from '../../components/icons';

const quickLinks = [
  {
    to: '/admin/users',
    label: 'Manage users',
    description: 'Accounts, roles, and access',
    icon: UsersIcon,
  },
  {
    to: '/admin/config',
    label: 'System configuration',
    description: 'Cooldown, limits, and maintenance',
    icon: SettingsIcon,
  },
  {
    to: '/admin/profile',
    label: 'Profile settings',
    description: 'Account and appearance',
    icon: UserIcon,
  },
];

const AdminDashboard = () => {
  const [stats, setStats] = useState(null);
  const [loading, setLoading] = useState(true);
  const { user } = useAuth();

  useEffect(() => {
    const fetchStats = async () => {
      try {
        const response = await getDashboardStats();
        if (response.success) {
          setStats(response.data);
        }
      } catch (error) {
        console.error('Failed to fetch stats:', error);
      } finally {
        setLoading(false);
      }
    };

    fetchStats();
  }, []);

  return (
    <DashboardLayout
      eyebrow="Overview"
      title="Admin dashboard"
      description="Platform health, user accounts, and fleet operations at a glance."
      actions={
        <Link
          to="/admin/users"
          className="inline-flex h-9 items-center gap-2 rounded-md border border-line bg-surface px-3.5 text-sm font-medium text-ink shadow-sm transition-colors hover:bg-surface-2"
        >
          Manage users
          <ArrowRightIcon className="h-4 w-4" />
        </Link>
      }
    >
      {loading ? (
        <LoadingState />
      ) : (
        <>
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
            <StatCard
              label="Total users"
              value={stats?.totalUsers || 0}
              hint="Across every role"
              icon={<UsersIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Total buses"
              value={stats?.totalBuses || 0}
              hint="Registered fleet"
              icon={<BusIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Total routes"
              value={stats?.totalRoutes || 0}
              hint="Active network"
              icon={<RouteIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Total drivers"
              value={stats?.totalDrivers || 0}
              hint="Operator workforce"
              icon={<IdCardIcon className="h-4 w-4" />}
            />
          </div>

          <div className="mt-6 grid grid-cols-1 gap-6 lg:grid-cols-3">
            <Card className="lg:col-span-2">
              <CardHeader
                title="Quick actions"
                description="Jump into the most common administration tasks."
              />
              <div className="grid grid-cols-1 gap-2 p-4 sm:grid-cols-2">
                {quickLinks.map((item) => {
                  const ItemIcon = item.icon;
                  return (
                    <Link
                      key={item.to}
                      to={item.to}
                      className="group flex items-center gap-3 rounded-md border border-line bg-surface px-3 py-2.5 transition-colors hover:bg-surface-2"
                    >
                      <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-md border border-line bg-surface-2 text-muted transition-colors group-hover:text-primary dark:group-hover:text-accent">
                        <ItemIcon className="h-4 w-4" />
                      </span>
                      <span className="min-w-0 flex-1">
                        <span className="block text-[13px] font-medium text-ink">{item.label}</span>
                        <span className="block truncate text-xs text-muted">
                          {item.description}
                        </span>
                      </span>
                      <ChevronRightIcon className="h-4 w-4 shrink-0 text-faint transition-transform group-hover:translate-x-0.5" />
                    </Link>
                  );
                })}
              </div>
            </Card>

            <Card className="h-fit">
              <CardHeader title="Console access" description="Your current session." />
              <div className="space-y-4 px-5 py-5">
                <div className="flex items-center gap-3">
                  <Avatar name={user?.fullName} className="h-10 w-10 text-sm" />
                  <div className="min-w-0">
                    <p className="truncate text-sm font-medium text-ink">{user?.fullName}</p>
                    <p className="truncate text-xs text-muted">{user?.email}</p>
                  </div>
                </div>
                <div className="flex items-center justify-between border-t border-line pt-3 text-xs">
                  <span className="text-muted">Role</span>
                  <Badge tone="green">Administrator</Badge>
                </div>
                <div className="flex items-center justify-between text-xs">
                  <span className="text-muted">Session</span>
                  <span className="inline-flex items-center gap-1.5 text-ink">
                    <span className="h-1.5 w-1.5 rounded-full bg-emerald-500" />
                    Active
                  </span>
                </div>
              </div>
            </Card>
          </div>
        </>
      )}
    </DashboardLayout>
  );
};

export default AdminDashboard;
