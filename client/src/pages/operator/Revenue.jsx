import React, { useEffect, useState } from 'react';
import DashboardLayout from '../../components/DashboardLayout';
import { getRevenue } from '../../api/operator';
import {
  Badge,
  Card,
  CardHeader,
  EmptyState,
  LoadingState,
  StatCard,
  Table,
  TableWrap,
  Td,
  Th,
  Tr,
  cn,
} from '../../components/ui';
import {
  BusIcon,
  ChartIcon,
  RouteIcon,
  TicketIcon,
  TrendingIcon,
  UsersIcon,
  WalletIcon,
} from '../../components/icons';

const money = (value) => `ETB ${Number(value || 0).toFixed(2)}`;

const groupTabs = [
  {
    id: 'driver',
    label: 'Drivers',
    description: 'Completed trips and fare debits grouped by driver.',
    labelHeader: 'Driver',
    icon: UsersIcon,
    key: 'byDriver',
  },
  {
    id: 'bus',
    label: 'Buses',
    description: 'Completed trips and fare debits grouped by bus.',
    labelHeader: 'Bus',
    icon: BusIcon,
    key: 'byBus',
  },
  {
    id: 'route',
    label: 'Routes',
    description: 'Completed trips and fare debits grouped by route.',
    labelHeader: 'Route',
    icon: RouteIcon,
    key: 'byRoute',
  },
];

const Revenue = () => {
  const [revenueData, setRevenueData] = useState(null);
  const [loading, setLoading] = useState(true);
  const [activeTab, setActiveTab] = useState('driver');

  useEffect(() => {
    const fetchRevenue = async () => {
      try {
        const response = await getRevenue();
        if (response.success) {
          setRevenueData(response.data);
        }
      } catch (error) {
        console.error('Failed to fetch revenue:', error);
      } finally {
        setLoading(false);
      }
    };

    fetchRevenue();
  }, []);

  const activeGroup = groupTabs.find((tab) => tab.id === activeTab) || groupTabs[0];
  const ActiveGroupIcon = activeGroup.icon;
  const rows = revenueData?.[activeGroup.key] || [];
  const averageFare =
    revenueData?.totalTickets > 0
      ? Number(revenueData.totalRevenue) / Number(revenueData.totalTickets)
      : 0;

  return (
    <DashboardLayout
      eyebrow="Operations"
      title="Revenue report"
      description="Completed NFC fares, wallet debits, and performance across the operator's fleet."
      actions={<Badge tone="green" dot>Live fare data</Badge>}
    >
      {loading ? (
        <LoadingState />
      ) : (
        <>
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
            <StatCard
              label="Completed trips"
              value={revenueData?.totalTickets || 0}
              hint="Successful NFC taps"
              icon={<TicketIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Ticket revenue"
              value={money(revenueData?.totalRevenue)}
              hint={`Average ${money(averageFare)} per trip`}
              icon={<TrendingIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Fare debits"
              value={revenueData?.totalDebitTransactions || 0}
              hint="Wallet debit transactions"
              icon={<WalletIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Debit total"
              value={money(revenueData?.totalDebitAmount)}
              hint="Sum of fare debits"
              icon={<ChartIcon className="h-4 w-4" />}
            />
          </div>

          <Card className="mt-6">
            <CardHeader
              title="Performance breakdown"
              description={activeGroup.description}
              actions={
                <div className="flex rounded-md border border-line bg-surface-2 p-0.5">
                  {groupTabs.map((tab) => {
                    const TabIcon = tab.icon;
                    const active = activeTab === tab.id;
                    return (
                      <button
                        key={tab.id}
                        type="button"
                        onClick={() => setActiveTab(tab.id)}
                        className={cn(
                          'inline-flex h-7 items-center gap-1.5 rounded px-2.5 text-xs font-medium transition-colors',
                          active
                            ? 'bg-surface text-ink shadow-sm'
                            : 'text-muted hover:text-ink'
                        )}
                      >
                        <TabIcon className="h-3.5 w-3.5" />
                        {tab.label}
                      </button>
                    );
                  })}
                </div>
              }
            />

            {rows.length === 0 ? (
              <EmptyState
                icon={<ChartIcon className="h-4 w-4" />}
                title="No completed trips yet"
                description="Revenue will appear here after drivers start accepting NFC fares."
              />
            ) : (
              <TableWrap>
                <Table>
                  <thead>
                    <tr>
                      <Th>{activeGroup.labelHeader}</Th>
                      <Th className="text-right">Trips</Th>
                      <Th className="text-right">Ticket revenue</Th>
                      <Th className="text-right">Debit txns</Th>
                      <Th className="text-right">Debit total</Th>
                    </tr>
                  </thead>
                  <tbody>
                    {rows.map((row) => (
                      <Tr key={row.id}>
                        <Td>
                          <div className="flex items-center gap-2.5">
                            <span className="flex h-7 w-7 shrink-0 items-center justify-center rounded-md border border-line bg-surface-2 text-muted">
                              <ActiveGroupIcon className="h-3.5 w-3.5" />
                            </span>
                            <span className="truncate font-medium text-ink">{row.label}</span>
                          </div>
                        </Td>
                        <Td className="text-right tabular-nums text-muted">{row.trips}</Td>
                        <Td className="text-right font-medium tabular-nums text-ink">
                          {money(row.ticketRevenue)}
                        </Td>
                        <Td className="text-right tabular-nums text-muted">
                          {row.debitTransactions}
                        </Td>
                        <Td className="text-right tabular-nums text-muted">
                          {money(row.debitRevenue)}
                        </Td>
                      </Tr>
                    ))}
                  </tbody>
                </Table>
              </TableWrap>
            )}
          </Card>

          <Card className="mt-6">
            <CardHeader
              title="Recent trips"
              description="The latest completed NFC fares across the fleet."
              actions={<Badge tone="neutral">{revenueData?.recentTrips?.length || 0} shown</Badge>}
            />
            {!revenueData?.recentTrips?.length ? (
              <EmptyState
                icon={<TicketIcon className="h-4 w-4" />}
                title="No recent trips"
                description="Completed fares will be listed here as they happen."
              />
            ) : (
              <TableWrap>
                <Table>
                  <thead>
                    <tr>
                      <Th>Fare</Th>
                      <Th>Route</Th>
                      <Th>Bus</Th>
                      <Th>Driver</Th>
                      <Th>Card</Th>
                      <Th>Date</Th>
                    </tr>
                  </thead>
                  <tbody>
                    {revenueData.recentTrips.map((trip) => (
                      <Tr key={trip._id}>
                        <Td className="whitespace-nowrap font-medium tabular-nums text-ink">
                          {money(trip.fareAmount)}
                        </Td>
                        <Td className="whitespace-nowrap text-muted">
                          {trip.routeId?.routeName || 'Unknown route'}
                        </Td>
                        <Td className="whitespace-nowrap">
                          <span className="font-mono text-xs text-muted">
                            {trip.busId?.plateNumber || 'Unknown bus'}
                          </span>
                        </Td>
                        <Td className="whitespace-nowrap text-muted">
                          {trip.driverId?.fullName || 'Unknown driver'}
                        </Td>
                        <Td className="whitespace-nowrap">
                          <span className="rounded border border-line bg-surface-2 px-1.5 py-0.5 font-mono text-[11px] text-muted">
                            {trip.cardUID}
                          </span>
                        </Td>
                        <Td className="whitespace-nowrap text-xs text-muted">
                          {new Date(trip.createdAt).toLocaleString()}
                        </Td>
                      </Tr>
                    ))}
                  </tbody>
                </Table>
              </TableWrap>
            )}
          </Card>
        </>
      )}
    </DashboardLayout>
  );
};

export default Revenue;
