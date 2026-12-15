import React, { useEffect, useState } from 'react';
import DashboardLayout from '../../components/DashboardLayout';
import { getRevenue } from '../../api/operator';
import {
  Badge,
  Card,
  CardHeader,
  EmptyState,
  LoadingState,
  SearchInput,
  SortableTh,
  StatCard,
  Table,
  TableFilter,
  TableWrap,
  Td,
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
import { sortRows, toggleSort } from '../../lib/table';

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
  const [performanceQuery, setPerformanceQuery] = useState('');
  const [performanceFilter, setPerformanceFilter] = useState('all');
  const [performanceSort, setPerformanceSort] = useState({
    key: 'ticketRevenue',
    direction: 'desc',
  });
  const [tripQuery, setTripQuery] = useState('');
  const [tripFareFilter, setTripFareFilter] = useState('all');
  const [tripSort, setTripSort] = useState({ key: 'createdAt', direction: 'desc' });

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

  const performanceSearch = performanceQuery.trim().toLowerCase();
  const filteredRows = rows.filter((row) => {
    const matchesSearch = String(row.label || '')
      .toLowerCase()
      .includes(performanceSearch);
    const matchesType =
      performanceFilter === 'all' ||
      (performanceFilter === 'tickets'
        ? Number(row.ticketRevenue || 0) > 0
        : Number(row.debitTransactions || 0) > 0);

    return matchesSearch && matchesType;
  });

  const sortedRows = sortRows(filteredRows, performanceSort, {
    label: (row) => row.label,
    trips: (row) => Number(row.trips || 0),
    ticketRevenue: (row) => Number(row.ticketRevenue || 0),
    debitTransactions: (row) => Number(row.debitTransactions || 0),
    debitRevenue: (row) => Number(row.debitRevenue || 0),
  });

  const recentTrips = revenueData?.recentTrips || [];
  const tripSearch = tripQuery.trim().toLowerCase();
  const filteredTrips = recentTrips.filter((trip) => {
    const matchesSearch = [
      trip.routeId?.routeName,
      trip.busId?.plateNumber,
      trip.driverId?.fullName,
      trip.cardUID,
    ].some((value) => String(value || '').toLowerCase().includes(tripSearch));

    const fare = Number(trip.fareAmount || 0);
    const matchesFare =
      tripFareFilter === 'all' ||
      (tripFareFilter === 'low' && fare < 10) ||
      (tripFareFilter === 'medium' && fare >= 10 && fare <= 20) ||
      (tripFareFilter === 'high' && fare > 20);

    return matchesSearch && matchesFare;
  });

  const sortedTrips = sortRows(filteredTrips, tripSort, {
    fareAmount: (trip) => Number(trip.fareAmount || 0),
    route: (trip) => trip.routeId?.routeName || '',
    bus: (trip) => trip.busId?.plateNumber || '',
    driver: (trip) => trip.driverId?.fullName || '',
    cardUID: (trip) => trip.cardUID || '',
    createdAt: (trip) => new Date(trip.createdAt).getTime(),
  });

  const handlePerformanceSort = (key) =>
    setPerformanceSort((current) => toggleSort(current, key));
  const handleTripSort = (key) => setTripSort((current) => toggleSort(current, key));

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
                <div className="flex flex-wrap items-center gap-2">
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
                  <SearchInput
                    value={performanceQuery}
                    onChange={(event) => setPerformanceQuery(event.target.value)}
                    placeholder={`Search ${activeGroup.label.toLowerCase()}...`}
                    className="w-full sm:w-48"
                  />
                  <TableFilter
                    label="Filter performance rows"
                    value={performanceFilter}
                    onChange={(event) => setPerformanceFilter(event.target.value)}
                    options={[
                      { value: 'all', label: 'All rows' },
                      { value: 'tickets', label: 'Ticket revenue' },
                      { value: 'debits', label: 'Debit activity' },
                    ]}
                  />
                </div>
              }
            />

            {sortedRows.length === 0 ? (
              <EmptyState
                icon={<ChartIcon className="h-4 w-4" />}
                title={rows.length === 0 ? 'No completed trips yet' : 'No matching rows'}
                description={
                  rows.length === 0
                    ? 'Revenue will appear here after drivers start accepting NFC fares.'
                    : 'Try a different search term or filter.'
                }
              />
            ) : (
              <TableWrap>
                <Table>
                  <thead>
                    <tr>
                      <SortableTh
                        sortKey="label"
                        sort={performanceSort}
                        onSort={handlePerformanceSort}
                      >
                        {activeGroup.labelHeader}
                      </SortableTh>
                      <SortableTh
                        sortKey="trips"
                        sort={performanceSort}
                        onSort={handlePerformanceSort}
                        align="right"
                      >
                        Trips
                      </SortableTh>
                      <SortableTh
                        sortKey="ticketRevenue"
                        sort={performanceSort}
                        onSort={handlePerformanceSort}
                        align="right"
                      >
                        Ticket revenue
                      </SortableTh>
                      <SortableTh
                        sortKey="debitTransactions"
                        sort={performanceSort}
                        onSort={handlePerformanceSort}
                        align="right"
                      >
                        Debit txns
                      </SortableTh>
                      <SortableTh
                        sortKey="debitRevenue"
                        sort={performanceSort}
                        onSort={handlePerformanceSort}
                        align="right"
                      >
                        Debit total
                      </SortableTh>
                    </tr>
                  </thead>
                  <tbody>
                    {sortedRows.map((row) => (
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
              actions={
                <div className="flex flex-wrap items-center gap-2">
                  <SearchInput
                    value={tripQuery}
                    onChange={(event) => setTripQuery(event.target.value)}
                    placeholder="Search trips..."
                    className="w-full sm:w-48"
                  />
                  <TableFilter
                    label="Filter recent trips by fare"
                    value={tripFareFilter}
                    onChange={(event) => setTripFareFilter(event.target.value)}
                    options={[
                      { value: 'all', label: 'All fares' },
                      { value: 'low', label: 'Under ETB 10' },
                      { value: 'medium', label: 'ETB 10 – 20' },
                      { value: 'high', label: 'Above ETB 20' },
                    ]}
                  />
                  <Badge tone="neutral">
                    {filteredTrips.length} of {recentTrips.length}
                  </Badge>
                </div>
              }
            />
            {sortedTrips.length === 0 ? (
              <EmptyState
                icon={<TicketIcon className="h-4 w-4" />}
                title={recentTrips.length === 0 ? 'No recent trips' : 'No matching trips'}
                description={
                  recentTrips.length === 0
                    ? 'Completed fares will be listed here as they happen.'
                    : 'Try a different search term or fare filter.'
                }
              />
            ) : (
              <TableWrap>
                <Table>
                  <thead>
                    <tr>
                      <SortableTh
                        sortKey="fareAmount"
                        sort={tripSort}
                        onSort={handleTripSort}
                      >
                        Fare
                      </SortableTh>
                      <SortableTh sortKey="route" sort={tripSort} onSort={handleTripSort}>
                        Route
                      </SortableTh>
                      <SortableTh sortKey="bus" sort={tripSort} onSort={handleTripSort}>
                        Bus
                      </SortableTh>
                      <SortableTh sortKey="driver" sort={tripSort} onSort={handleTripSort}>
                        Driver
                      </SortableTh>
                      <SortableTh sortKey="cardUID" sort={tripSort} onSort={handleTripSort}>
                        Card
                      </SortableTh>
                      <SortableTh sortKey="createdAt" sort={tripSort} onSort={handleTripSort}>
                        Date
                      </SortableTh>
                    </tr>
                  </thead>
                  <tbody>
                    {sortedTrips.map((trip) => (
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
