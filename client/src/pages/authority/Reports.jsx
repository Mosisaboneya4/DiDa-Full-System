import React, { useEffect, useState } from 'react';
import DashboardLayout from '../../components/DashboardLayout';
import { getReports } from '../../api/authority';
import {
  Avatar,
  Badge,
  Button,
  Card,
  CardHeader,
  EmptyState,
  Field,
  Input,
  LoadingState,
  SearchInput,
  SortableTh,
  Spinner,
  StatCard,
  Table,
  TableFilter,
  TableWrap,
  Td,
  Tr,
  cn,
} from '../../components/ui';
import {
  AlertIcon,
  CalendarIcon,
  MessageIcon,
  ShieldIcon,
  TicketIcon,
  TrendingIcon,
} from '../../components/icons';
import { sortRows, toggleSort } from '../../lib/table';

const money = (value) => `ETB ${Number(value || 0).toFixed(2)}`;

const toDateInput = (date) => {
  const local = new Date(date.getTime() - date.getTimezoneOffset() * 60000);
  return local.toISOString().slice(0, 10);
};

const ticketFilters = [
  { id: 'all', label: 'All' },
  { id: 'Completed', label: 'Completed' },
  { id: 'Failed', label: 'Failed' },
];

const Reports = () => {
  const [reports, setReports] = useState(null);
  const [loading, setLoading] = useState(true);
  const [refreshing, setRefreshing] = useState(false);
  const [startDate, setStartDate] = useState('');
  const [endDate, setEndDate] = useState('');
  const [ticketFilter, setTicketFilter] = useState('all');
  const [ticketQuery, setTicketQuery] = useState('');
  const [ticketSort, setTicketSort] = useState({ key: 'createdAt', direction: 'desc' });
  const [complaintQuery, setComplaintQuery] = useState('');
  const [complaintStatusFilter, setComplaintStatusFilter] = useState('all');
  const [complaintSort, setComplaintSort] = useState({ key: 'createdAt', direction: 'desc' });

  useEffect(() => {
    let active = true;

    const fetchReports = async () => {
      setRefreshing(true);
      try {
        const response = await getReports(startDate, endDate);
        if (active && response.success) {
          setReports(response.data);
        }
      } catch (error) {
        console.error('Failed to fetch reports:', error);
      } finally {
        if (active) {
          setLoading(false);
          setRefreshing(false);
        }
      }
    };

    fetchReports();

    return () => {
      active = false;
    };
  }, [startDate, endDate]);

  const summary = reports?.summary;
  const tickets = reports?.tickets || [];
  const ticketSearch = ticketQuery.trim().toLowerCase();
  const filteredTickets = tickets.filter((ticket) => {
    const matchesFilter = ticketFilter === 'all' || ticket.status === ticketFilter;
    const matchesSearch = [
      ticket.routeId?.routeName,
      ticket.busId?.plateNumber,
      ticket.driverId?.fullName,
      ticket.cardUID,
      ticket.status,
    ].some((value) => String(value || '').toLowerCase().includes(ticketSearch));

    return matchesFilter && matchesSearch;
  });

  const sortedTickets = sortRows(filteredTickets, ticketSort, {
    route: (ticket) => ticket.routeId?.routeName || '',
    bus: (ticket) => ticket.busId?.plateNumber || '',
    driver: (ticket) => ticket.driverId?.fullName || '',
    cardUID: (ticket) => ticket.cardUID || '',
    fareAmount: (ticket) => Number(ticket.fareAmount || 0),
    status: (ticket) => ticket.status,
    createdAt: (ticket) => new Date(ticket.createdAt).getTime(),
  });

  const handleTicketSort = (key) => setTicketSort((current) => toggleSort(current, key));

  const complaints = reports?.complaints || [];
  const complaintSearch = complaintQuery.trim().toLowerCase();
  const filteredComplaints = complaints.filter((complaint) => {
    const matchesStatus =
      complaintStatusFilter === 'all' || complaint.status === complaintStatusFilter;
    const matchesSearch = [
      complaint.reporterId?.fullName,
      complaint.reporterRole,
      complaint.description,
      complaint.status,
    ].some((value) => String(value || '').toLowerCase().includes(complaintSearch));

    return matchesStatus && matchesSearch;
  });

  const sortedComplaints = sortRows(filteredComplaints, complaintSort, {
    reporter: (complaint) => complaint.reporterId?.fullName || '',
    reporterRole: (complaint) => complaint.reporterRole || '',
    description: (complaint) => complaint.description,
    status: (complaint) => complaint.status,
    createdAt: (complaint) => new Date(complaint.createdAt).getTime(),
  });

  const handleComplaintSort = (key) =>
    setComplaintSort((current) => toggleSort(current, key));

  const setQuickRange = (days) => {
    const end = new Date();
    const start = new Date();
    start.setDate(start.getDate() - (days - 1));
    setStartDate(toDateInput(start));
    setEndDate(toDateInput(end));
  };

  const clearDates = () => {
    setStartDate('');
    setEndDate('');
  };

  return (
    <DashboardLayout
      eyebrow="Oversight"
      title="Audit reports"
      description="Trips, revenue, failed taps, and complaints for the selected reporting period."
      actions={
        <Badge tone={refreshing ? 'blue' : 'neutral'}>
          {refreshing ? (
            <>
              <Spinner className="h-3 w-3" />
              Refreshing
            </>
          ) : (
            <>
              <ShieldIcon className="h-3.5 w-3.5" />
              Audit ready
            </>
          )}
        </Badge>
      }
    >
      {loading ? (
        <LoadingState />
      ) : (
        <>
          <Card>
            <CardHeader
              title="Reporting period"
              description="Leave both dates empty to include every record."
              actions={
                <div className="flex flex-wrap items-center gap-2">
                  <Button variant="secondary" size="sm" onClick={() => setQuickRange(7)}>
                    Last 7 days
                  </Button>
                  <Button variant="secondary" size="sm" onClick={() => setQuickRange(30)}>
                    Last 30 days
                  </Button>
                  {(startDate || endDate) && (
                    <Button variant="ghost" size="sm" onClick={clearDates}>
                      Clear
                    </Button>
                  )}
                </div>
              }
            />
            <div className="flex flex-wrap items-end gap-4 px-5 py-4">
              <Field label="Start date" htmlFor="startDate" className="w-full sm:w-44">
                <Input
                  id="startDate"
                  type="date"
                  value={startDate}
                  onChange={(event) => setStartDate(event.target.value)}
                />
              </Field>
              <Field label="End date" htmlFor="endDate" className="w-full sm:w-44">
                <Input
                  id="endDate"
                  type="date"
                  value={endDate}
                  onChange={(event) => setEndDate(event.target.value)}
                />
              </Field>
              <div className="flex h-9 items-center gap-2 pb-0.5 text-xs text-muted">
                <CalendarIcon className="h-3.5 w-3.5 text-faint" />
                {startDate || endDate
                  ? `${startDate || 'Beginning'} to ${endDate || 'Today'}`
                  : 'All records'}
              </div>
            </div>
          </Card>

          <div className="mt-6 grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
            <StatCard
              label="Total trips"
              value={summary?.totalTrips || 0}
              hint={`${summary?.completedTickets || 0} completed`}
              icon={<TicketIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Revenue"
              value={money(summary?.totalRevenue)}
              hint="Completed tickets only"
              icon={<TrendingIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Failed taps"
              value={summary?.failedTaps || 0}
              hint="Declined fare attempts"
              icon={<AlertIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Complaints"
              value={reports?.complaints?.length || 0}
              hint="In this period"
              icon={<MessageIcon className="h-4 w-4" />}
            />
          </div>

          <div className="mt-6 space-y-6">
            <Card>
              <CardHeader
                title="Trips, revenue & failed taps"
                description="Every NFC tap recorded in the selected period."
                actions={
                  <div className="flex flex-wrap items-center gap-2">
                    <div className="flex rounded-md border border-line bg-surface-2 p-0.5">
                      {ticketFilters.map((filter) => (
                        <button
                          key={filter.id}
                          type="button"
                          onClick={() => setTicketFilter(filter.id)}
                          className={cn(
                            'inline-flex h-7 items-center rounded px-2.5 text-xs font-medium transition-colors',
                            ticketFilter === filter.id
                              ? 'bg-surface text-ink shadow-sm'
                              : 'text-muted hover:text-ink'
                          )}
                        >
                          {filter.label}
                        </button>
                      ))}
                    </div>
                    <SearchInput
                      value={ticketQuery}
                      onChange={(event) => setTicketQuery(event.target.value)}
                      placeholder="Search trips..."
                      className="w-full sm:w-52"
                    />
                  </div>
                }
              />

              {sortedTickets.length === 0 ? (
                <EmptyState
                  icon={<ShieldIcon className="h-4 w-4" />}
                  title={tickets.length === 0 ? 'No trips in this period' : 'No matching trips'}
                  description={
                    tickets.length === 0
                      ? 'Try widening the reporting dates.'
                      : 'Try a different search term or status filter.'
                  }
                />
              ) : (
                <TableWrap>
                  <Table>
                    <thead>
                      <tr>
                        <SortableTh sortKey="route" sort={ticketSort} onSort={handleTicketSort}>
                          Route
                        </SortableTh>
                        <SortableTh sortKey="bus" sort={ticketSort} onSort={handleTicketSort}>
                          Bus
                        </SortableTh>
                        <SortableTh sortKey="driver" sort={ticketSort} onSort={handleTicketSort}>
                          Driver
                        </SortableTh>
                        <SortableTh sortKey="cardUID" sort={ticketSort} onSort={handleTicketSort}>
                          Card
                        </SortableTh>
                        <SortableTh
                          sortKey="fareAmount"
                          sort={ticketSort}
                          onSort={handleTicketSort}
                          align="right"
                        >
                          Fare
                        </SortableTh>
                        <SortableTh sortKey="status" sort={ticketSort} onSort={handleTicketSort}>
                          Status
                        </SortableTh>
                        <SortableTh
                          sortKey="createdAt"
                          sort={ticketSort}
                          onSort={handleTicketSort}
                        >
                          Date
                        </SortableTh>
                      </tr>
                    </thead>
                    <tbody>
                      {sortedTickets.map((ticket) => (
                        <Tr key={ticket._id}>
                          <Td className="whitespace-nowrap font-medium text-ink">
                            {ticket.routeId?.routeName || 'Unknown'}
                          </Td>
                          <Td className="whitespace-nowrap">
                            <span className="font-mono text-xs text-muted">
                              {ticket.busId?.plateNumber || 'Unknown'}
                            </span>
                          </Td>
                          <Td className="whitespace-nowrap text-muted">
                            {ticket.driverId?.fullName || 'Unknown'}
                          </Td>
                          <Td className="whitespace-nowrap">
                            <span className="rounded border border-line bg-surface-2 px-1.5 py-0.5 font-mono text-[11px] text-muted">
                              {ticket.cardUID}
                            </span>
                          </Td>
                          <Td className="whitespace-nowrap text-right font-medium tabular-nums text-ink">
                            {money(ticket.fareAmount)}
                          </Td>
                          <Td>
                            <Badge
                              tone={ticket.status === 'Completed' ? 'green' : 'red'}
                              dot
                            >
                              {ticket.status}
                            </Badge>
                          </Td>
                          <Td className="whitespace-nowrap text-xs text-muted">
                            {new Date(ticket.createdAt).toLocaleString()}
                          </Td>
                        </Tr>
                      ))}
                    </tbody>
                  </Table>
                </TableWrap>
              )}
            </Card>

            <Card>
              <CardHeader
                title="Complaints"
                description="Passenger and staff reports filed in the selected period."
                actions={
                  <div className="flex flex-wrap items-center gap-2">
                    <SearchInput
                      value={complaintQuery}
                      onChange={(event) => setComplaintQuery(event.target.value)}
                      placeholder="Search complaints..."
                      className="w-full sm:w-52"
                    />
                    <TableFilter
                      label="Filter complaints by status"
                      value={complaintStatusFilter}
                      onChange={(event) => setComplaintStatusFilter(event.target.value)}
                      options={[
                        { value: 'all', label: 'All statuses' },
                        { value: 'Pending', label: 'Pending' },
                        { value: 'Solved', label: 'Solved' },
                      ]}
                    />
                  </div>
                }
              />
              {sortedComplaints.length === 0 ? (
                <EmptyState
                  icon={<MessageIcon className="h-4 w-4" />}
                  title={
                    complaints.length === 0
                      ? 'No complaints in this period'
                      : 'No matching complaints'
                  }
                  description={
                    complaints.length === 0
                      ? 'Reports submitted by passengers and staff will appear here.'
                      : 'Try a different search term or status filter.'
                  }
                />
              ) : (
                <TableWrap>
                  <Table>
                    <thead>
                      <tr>
                        <SortableTh
                          sortKey="reporter"
                          sort={complaintSort}
                          onSort={handleComplaintSort}
                        >
                          Reporter
                        </SortableTh>
                        <SortableTh
                          sortKey="reporterRole"
                          sort={complaintSort}
                          onSort={handleComplaintSort}
                        >
                          Role
                        </SortableTh>
                        <SortableTh
                          sortKey="description"
                          sort={complaintSort}
                          onSort={handleComplaintSort}
                        >
                          Description
                        </SortableTh>
                        <SortableTh
                          sortKey="status"
                          sort={complaintSort}
                          onSort={handleComplaintSort}
                        >
                          Status
                        </SortableTh>
                        <SortableTh
                          sortKey="createdAt"
                          sort={complaintSort}
                          onSort={handleComplaintSort}
                        >
                          Date
                        </SortableTh>
                      </tr>
                    </thead>
                    <tbody>
                      {sortedComplaints.map((complaint) => (
                        <Tr key={complaint._id}>
                          <Td>
                            <div className="flex items-center gap-2.5">
                              <Avatar
                                name={complaint.reporterId?.fullName}
                                className="h-7 w-7 text-[10px]"
                              />
                              <span className="truncate text-[13px] text-ink">
                                {complaint.reporterId?.fullName || 'Unknown'}
                              </span>
                            </div>
                          </Td>
                          <Td className="whitespace-nowrap capitalize text-muted">
                            {complaint.reporterRole?.replace('_', ' ') || 'Unknown'}
                          </Td>
                          <Td className="max-w-sm">
                            <p className="line-clamp-2 text-[13px] leading-relaxed text-muted">
                              {complaint.description}
                            </p>
                          </Td>
                          <Td>
                            <Badge
                              tone={complaint.status === 'Solved' ? 'green' : 'amber'}
                              dot
                            >
                              {complaint.status}
                            </Badge>
                          </Td>
                          <Td className="whitespace-nowrap text-xs text-muted">
                            {new Date(complaint.createdAt).toLocaleDateString()}
                          </Td>
                        </Tr>
                      ))}
                    </tbody>
                  </Table>
                </TableWrap>
              )}
            </Card>
          </div>
        </>
      )}
    </DashboardLayout>
  );
};

export default Reports;
